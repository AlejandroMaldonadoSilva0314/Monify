import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_gastos/core/theme/monify_palette.dart';
import 'package:lab_gastos/features/gastos/data/almacen_local.dart';
import 'package:lab_gastos/features/gastos/data/gasto_repository_local.dart';
import 'package:lab_gastos/features/gastos/logic/backup_service.dart';
import 'package:lab_gastos/features/gastos/logic/settings_service.dart';
import 'package:lab_gastos/features/gastos/models/app_settings.dart';
import 'package:lab_gastos/features/gastos/models/gasto.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> fixture(int version) => BackupService.leerJson(
  File('test/fixtures/monify_respaldo_v$version.json').readAsStringSync(),
);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final repo = GastoRepositoryLocal();
  final backup = BackupService(repo);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'v2 importa todas las colecciones y conserva preferencias al exportar y restaurar',
    () async {
      final archivo = fixture(2);
      expect(await backup.importar(archivo), 6);
      final settings = await SettingsService().cargar();
      expect(settings.paleta, MonifyPalette.aurora);
      expect(settings.tema, TemaApp.oscuro);
      expect(settings.diaInicioSemana, DiaSemana.jueves);
      expect(settings.horaRecordatorio, 19);
      expect(settings.minutoRecordatorio, 10);
      expect(settings.presupuestoSemanal, 140000);
      expect(settings.onboardingCompletado, isFalse);
      expect((await repo.obtenerCategorias()).last.id, 'demo-categoria');
      expect((await repo.obtenerMetas()).single.montoActual, 12500.10);
      expect((await repo.obtenerBolsillos()).single.saldoInicial, 10000.50);
      expect((await repo.obtenerFiados()).single.nota, 'Demostración');

      final temp = await Directory.systemTemp.createTemp('monify-test-');
      addTearDown(() => temp.delete(recursive: true));
      const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
      final messenger = binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(pathProvider, (call) async {
        expect(call.method, 'getTemporaryDirectory');
        return temp.path;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(pathProvider, null));
      final exportado = await backup.exportar();
      expect(exportado.name, 'monify_backup.json');
      final datos = BackupService.leerJson(await exportado.readAsString());
      expect(datos['version'], 2);
      datos.remove('fecha');
      archivo.remove('fecha');
      expect(datos, archivo);

      datos['fecha'] = DateTime.now().toIso8601String();
      SharedPreferences.setMockInitialValues({});
      expect(await backup.importar(datos), 6);
      final restaurado = await backup.exportarDatos();
      restaurado.remove('fecha');
      datos.remove('fecha');
      expect(restaurado, datos);
    },
  );

  test(
    'importaciones simultáneas e importación repetida respetan los identificadores',
    () async {
      final archivo = fixture(2);
      expect(
        await Future.wait([backup.importar(archivo), backup.importar(archivo)]),
        [6, 0],
      );
      expect(await backup.importar(archivo), 0);
      expect((await repo.obtenerGastos()).map((g) => g.id), [
        'demo-ingreso',
        'demo-gasto',
      ]);
      expect(await repo.obtenerMetas(), hasLength(1));
    },
  );

  test(
    'v1 carga su presupuesto y conserva preferencias que no incluía',
    () async {
      SharedPreferences.setMockInitialValues({
        'active_theme_id': 'ruby',
        'settings_tema': 0,
        'settings_dia_inicio_semana': 6,
        'settings_onboarding_completado': true,
      });
      await backup.comprobar(fixture(1));
      expect(await backup.importar(fixture(1)), 1);
      expect((await repo.obtenerGastos()).single.tipo, TipoTransaccion.gasto);
      final s = await SettingsService().cargar();
      expect(s.presupuestoSemanal, 90000);
      expect(s.paleta, MonifyPalette.ruby);
      expect(s.tema, TemaApp.claro);
      expect(s.diaInicioSemana, DiaSemana.domingo);
      expect(s.onboardingCompletado, isTrue);
    },
  );

  test(
    'el conflicto de un identificador rechaza todo y conserva los datos previos',
    () async {
      await backup.importar(fixture(1));
      final inicial = await backup.exportarDatos()
        ..remove('fecha');
      final archivo = fixture(2);
      (archivo['gastos'] as List).add({
        ...(fixture(1)['gastos'] as List).single as Map<String, dynamic>,
        'monto': 12000,
      });
      await expectLater(backup.comprobar(archivo), throwsFormatException);
      await expectLater(backup.importar(archivo), throwsFormatException);
      final finalizado = await backup.exportarDatos()
        ..remove('fecha');
      expect(finalizado, inicial);
    },
  );

  test(
    'valida completamente tipos, duplicados, fechas, montos y referencias',
    () async {
      final inicial = await backup.exportarDatos()
        ..remove('fecha');
      expect(
        () => BackupService.leerJson('{"version":'),
        throwsFormatException,
      );
      expect(() => BackupService.leerJson('[1,2,3]'), throwsFormatException);
      final casos = <String, void Function(Map<String, dynamic>)>{
        'versión desconocida': (d) => d['version'] = 3,
        'tipo de colección': (d) => d['gastos'] = 'lista',
        'fecha del archivo': (d) => d['fecha'] = '2026-02-30T00:00:00.000',
        'duplicado exacto': (d) => (d['gastos'] as List).add(d['gastos'][0]),
        'sin identificador': (d) => d['gastos'][0].remove('id'),
        'tipo monto': (d) => d['gastos'][0]['monto'] = '24.500',
        'monto cero': (d) => d['gastos'][0]['monto'] = 0,
        'monto negativo': (d) => d['gastos'][0]['monto'] = -12,
        'monto ilimitado': (d) => d['gastos'][0]['monto'] = double.infinity,
        'fecha inválida': (d) =>
            d['gastos'][0]['fecha'] = '2026-02-30T12:00:00',
        'zona inválida': (d) =>
            d['gastos'][0]['fecha'] = '2026-02-28T12:00:00+05:60',
        'tipo movimiento': (d) => d['gastos'][0]['tipo'] = 1,
        'bolsillo faltante': (d) => d['gastos'][0]['bolsilloId'] = 'otro',
        'categoría faltante': (d) => d['gastos'][0]['categoria'] = 'otra',
        'presupuesto inválido': (d) => d['presupuestoSemanal'] = -1,
        'inicio inválido': (d) =>
            d['preferencias']['diaInicioSemana'] = 'nunca',
        'tema inválido': (d) => d['preferencias']['paleta'] = 'inventada',
        'hora inválida': (d) => d['preferencias']['horaRecordatorio'] = 25,
      };
      for (final caso in casos.entries) {
        final archivo = fixture(2);
        caso.value(archivo);
        await expectLater(
          backup.importar(archivo),
          throwsFormatException,
          reason: caso.key,
        );
        final posterior = await backup.exportarDatos()
          ..remove('fecha');
        expect(posterior, inicial, reason: caso.key);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.containsKey(AlmacenLocal.diarioRestauracion), isFalse);
      }
    },
  );

  test(
    'un diario pendiente se recupera antes de exponer datos a la app',
    () async {
      final estable = fixture(1)['gastos'];
      final parcial = fixture(2)['gastos'];
      SharedPreferences.setMockInitialValues({
        AlmacenLocal.gastos: jsonEncode(parcial),
        AlmacenLocal.presupuesto: 140000.0,
        AlmacenLocal.diarioRestauracion: jsonEncode({
          AlmacenLocal.gastos: jsonEncode(estable),
          AlmacenLocal.presupuesto: null,
        }),
        AlmacenLocal.presupuestoAnterior: 90000.0,
      });
      expect((await repo.obtenerGastos()).single.id, 'demo-v1');
      expect(await repo.obtenerPresupuestoSemanal(), 90000);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(AlmacenLocal.diarioRestauracion), isFalse);
      expect(prefs.containsKey(AlmacenLocal.presupuesto), isFalse);
    },
  );

  test(
    'eliminar un bolsillo conserva el movimiento y lo deja sin asociación inexistente',
    () async {
      await backup.importar(fixture(2));
      await repo.eliminarBolsillo('demo-bolsillo');
      final ingresado = (await repo.obtenerGastos()).first;
      expect(ingresado.id, 'demo-ingreso');
      expect(ingresado.monto, 210000);
      expect(ingresado.bolsilloId, isNull);
      expect((await backup.exportarDatos())['bolsillos'], isEmpty);
    },
  );
}
