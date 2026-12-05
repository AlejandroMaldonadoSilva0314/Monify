import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lab_gastos/core/theme/app_theme.dart';
import 'package:lab_gastos/features/gastos/data/gasto_repository_local.dart';
import 'package:lab_gastos/features/gastos/logic/backup_service.dart';
import 'package:lab_gastos/features/gastos/logic/evaluador_avisos.dart';
import 'package:lab_gastos/features/gastos/logic/gastos_hormiga.dart';
import 'package:lab_gastos/features/gastos/logic/preferencias_analisis.dart';
import 'package:lab_gastos/features/gastos/models/app_settings.dart';
import 'package:lab_gastos/features/gastos/models/avisos_config.dart';
import 'package:lab_gastos/features/gastos/models/gasto.dart';
import 'package:lab_gastos/features/gastos/models/meta_ahorro.dart';
import 'package:lab_gastos/features/gastos/screens/avisos_screen.dart';
import 'package:lab_gastos/features/gastos/screens/gastos_hormiga_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Gasto gasto(
  String id,
  int dia,
  double monto, {
  bool ingreso = false,
  String categoria = 'comida',
}) => Gasto(
  id: id,
  titulo: id,
  monto: monto,
  fecha: DateTime(2025, 12, dia, 14),
  categoriaId: categoria,
  tipo: ingreso ? TipoTransaccion.ingreso : TipoTransaccion.gasto,
);

const sinSilencio = AvisosConfig(
  inicioSilencio: 0,
  finSilencio: 0,
  tipos: {
    TipoAviso.resumen,
    TipoAviso.presupuestoCerca,
    TipoAviso.presupuestoAgotado,
    TipoAviso.metaCerca,
    TipoAviso.metaAlcanzada,
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('es_CO'));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'el análisis y los avisos son legibles a 320 dp y texto al 200 %',
    (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(640, 1280);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final hoy = DateTime.now();
      final gastoHoy = gasto('Compra ficticia', 10, 5000).copyWith(fecha: hoy);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: GastosHormigaScreen(
            movimientos: [gastoHoy],
            categorias: const [],
            inicio: DiaSemana.lunes,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Total de gastos pequeños'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ver movimientos incluidos'),
        240,
      );
      await tester.tap(find.text('Ver movimientos incluidos'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Compra ficticia'), 240);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: AvisosScreen(repository: GastoRepositoryLocal()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Avisos inteligentes'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Fin del silencio'), 200);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'gastos hormiga incluye el umbral y compara los mismos días de ambas semanas',
    () {
      final datos = GastosHormiga().calcular(
        [
          gasto('tope', 10, 10000),
          gasto('otro', 9, 2500, categoria: 'transporte'),
          gasto('excluido', 10, 10000.01),
          gasto('salario', 10, 8000, ingreso: true),
          gasto('futuro', 11, 7000),
          gasto('comparable', 3, 4500),
          gasto('demasiado tarde', 4, 9000),
        ],
        umbral: 10000,
        inicio: DiaSemana.lunes,
        ahora: DateTime(2025, 12, 10, 17),
      );

      expect(datos.movimientos.map((g) => g.id), ['tope', 'otro']);
      expect(datos.total, 12500);
      expect(datos.promedio, 6250);
      expect(datos.categorias.map((c) => (c.key, c.value)), [
        ('comida', 10000.0),
        ('transporte', 2500.0),
      ]);
      expect(datos.totalAnterior, 4500);
      expect(datos.hayDatosAnteriores, isTrue);
      expect(datos.reduccion(10), 1250);
      expect(datos.reduccion(25), 3125);
    },
  );

  test(
    'el umbral y el inicio de semana se aplican incluso con periodos vacíos',
    () {
      final registros = [
        gasto('domingo', 7, 5000),
        gasto('miércoles', 10, 7000),
      ];
      final calculadora = GastosHormiga();
      final hoy = DateTime(2025, 12, 10);
      final domingo = calculadora.calcular(
        registros,
        umbral: 5000,
        inicio: DiaSemana.domingo,
        ahora: hoy,
      );
      final lunes = calculadora.calcular(
        registros,
        umbral: 5000,
        inicio: DiaSemana.lunes,
        ahora: hoy,
      );
      expect(domingo.movimientos.single.id, 'domingo');
      expect(lunes.movimientos, isEmpty);
      expect(lunes.promedio, 0);
      expect(lunes.hayDatosAnteriores, isFalse);
    },
  );

  test(
    'el umbral es editable y se lee de nuevo después de recargar preferencias',
    () async {
      expect(await PreferenciasAnalisis.umbral(), 10000);
      expect(() => PreferenciasAnalisis.guardarUmbral(-1), throwsArgumentError);
      await PreferenciasAnalisis.guardarUmbral(4850.25);
      await (await SharedPreferences.getInstance()).reload();
      expect(await PreferenciasAnalisis.umbral(), 4850.25);
    },
  );

  test(
    'los avisos respetan silencio, prioridades, cambios de presupuesto y metas reales',
    () {
      final datos = [gasto('actual', 10, 8000), gasto('anterior', 3, 2500)];
      final dia = DateTime(2025, 12, 10, 9);
      final metas = [
        MetaAhorro(
          id: 'real',
          nombre: 'Viaje',
          montoObjetivo: 15000,
          montoActual: 15500,
          fechaCreacion: dia,
        ),
        MetaAhorro(
          id: 'cerca',
          nombre: 'Equipo',
          montoObjetivo: 15000,
          montoActual: 12000,
          fechaCreacion: dia,
        ),
        MetaAhorro(
          id: 'manual',
          nombre: 'Manual',
          montoObjetivo: 15000,
          montoActual: 12000,
          fechaCreacion: dia,
          completada: true,
        ),
      ];
      final evaluador = EvaluadorAvisos();
      List<TipoAviso> tipos(
        double presupuesto,
        DateTime ahora,
        AvisosConfig config,
      ) => evaluador
          .evaluar(
            ahora: ahora,
            config: config,
            inicio: DiaSemana.domingo,
            presupuesto: presupuesto,
            gastos: datos,
            metas: metas,
          )
          .map((a) => a.tipo)
          .toList();
      expect(tipos(10000, dia, sinSilencio), [
        TipoAviso.metaAlcanzada,
        TipoAviso.presupuestoCerca,
        TipoAviso.metaCerca,
        TipoAviso.resumen,
      ]);
      expect(tipos(8000, dia, sinSilencio).first, TipoAviso.presupuestoAgotado);
      expect(
        tipos(90000, dia, sinSilencio),
        isNot(contains(TipoAviso.presupuestoCerca)),
      );

      final silencio = sinSilencio.copyWith(
        inicioSilencio: 22 * 60,
        finSilencio: 8 * 60,
      );
      expect(tipos(8000, DateTime(2025, 12, 10, 22), silencio), isEmpty);
      expect(tipos(8000, DateTime(2025, 12, 10, 7, 59), silencio), isEmpty);
      expect(tipos(8000, DateTime(2025, 12, 10, 8), silencio), isNotEmpty);
      expect(tipos(8000, dia, const AvisosConfig()), isEmpty);
    },
  );

  test(
    'dos evaluaciones concurrentes y un reinicio no repiten avisos',
    () async {
      final entregas = EntregasAvisos();
      const candidatos = [
        AvisoFinanciero(TipoAviso.presupuestoAgotado, 'semana'),
        AvisoFinanciero(TipoAviso.metaAlcanzada, 'meta'),
        AvisoFinanciero(TipoAviso.resumen, 'semana anterior'),
      ];
      final hoy = DateTime(2025, 12, 10, 12);
      final resultados = await Future.wait([
        entregas.reservar(candidatos, hoy),
        entregas.reservar(candidatos, hoy),
      ]);
      expect(resultados.expand((avisos) => avisos), candidatos.take(2));
      await (await SharedPreferences.getInstance()).reload();
      expect(await EntregasAvisos().reservar(candidatos, hoy), isEmpty);
      final manana = DateTime(2025, 12, 11, 12);
      expect(await EntregasAvisos().reservar(candidatos, manana), [
        candidatos.last,
      ]);
      await entregas.liberar(candidatos.last);
      expect(await EntregasAvisos().reservar(candidatos, manana), [
        candidatos.last,
      ]);
    },
  );

  test(
    'v2 restaura umbral y avisos sin transportar el historial de notificaciones',
    () async {
      final backup = BackupService(GastoRepositoryLocal());
      await PreferenciasAnalisis.guardarUmbral(12000);
      await PreferenciasAnalisis.guardarAvisos(sinSilencio);
      await EntregasAvisos().reservar([
        const AvisoFinanciero(TipoAviso.resumen, 'local'),
      ], DateTime(2025, 12, 10));
      final exportado = await backup.exportarDatos();
      final preferencias = exportado['preferencias'] as Map<String, dynamic>;
      expect(exportado['version'], 2);
      expect(preferencias['umbralGastosHormiga'], 12000);
      expect(preferencias['avisosFinancieros'], sinSilencio.toMap());
      expect(preferencias.values.toString(), isNot(contains('local')));

      SharedPreferences.setMockInitialValues({});
      expect(await backup.importar(exportado), 0);
      expect(await backup.importar(exportado), 0);
      expect(await PreferenciasAnalisis.umbral(), 12000);
      expect(
        (await PreferenciasAnalisis.avisos()).toMap(),
        sinSilencio.toMap(),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('monify_avisos_enviados'), isFalse);
    },
  );

  test(
    'v1 y v2 históricos conservan ajustes nuevos y un v2 inválido no los sobrescribe',
    () async {
      final backup = BackupService(GastoRepositoryLocal());
      for (final version in [1, 2]) {
        SharedPreferences.setMockInitialValues({});
        await PreferenciasAnalisis.guardarUmbral(7200);
        await PreferenciasAnalisis.guardarAvisos(sinSilencio);
        final historico = BackupService.leerJson(
          File(
            'test/fixtures/monify_respaldo_v$version.json',
          ).readAsStringSync(),
        );
        await backup.importar(historico);
        expect(await PreferenciasAnalisis.umbral(), 7200);
        expect(
          (await PreferenciasAnalisis.avisos()).toMap(),
          sinSilencio.toMap(),
        );
      }
      final corrupto = await backup.exportarDatos();
      final preferencias = corrupto['preferencias'] as Map<String, dynamic>;
      preferencias['avisosFinancieros'] = {
        'tipos': ['resumen'],
        'inicioSilencio': -1,
        'finSilencio': 480,
      };
      await expectLater(backup.importar(corrupto), throwsFormatException);
      expect(
        (await PreferenciasAnalisis.avisos()).toMap(),
        sinSilencio.toMap(),
      );
    },
  );
}
