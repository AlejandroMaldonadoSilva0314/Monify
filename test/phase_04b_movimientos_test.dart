import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_gastos/core/utils/montos.dart';
import 'package:lab_gastos/features/gastos/data/gasto_repository_local.dart';
import 'package:lab_gastos/features/gastos/logic/estadisticas_calculator.dart';
import 'package:lab_gastos/features/gastos/logic/insights_calculator.dart';
import 'package:lab_gastos/features/gastos/logic/presupuesto_semanal.dart';
import 'package:lab_gastos/features/gastos/logic/saldo_bolsillo.dart';
import 'package:lab_gastos/features/gastos/logic/transaccion_filter.dart';
import 'package:lab_gastos/features/gastos/models/app_settings.dart';
import 'package:lab_gastos/features/gastos/models/bolsillo.dart';
import 'package:lab_gastos/features/gastos/models/gasto.dart';
import 'package:lab_gastos/features/gastos/models/transaccion_filtro.dart';
import 'package:lab_gastos/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Gasto movimiento(
  String id,
  DateTime fecha, {
  double monto = 8000,
  String titulo = 'Café de prueba',
  String categoria = 'comida',
  String? bolsillo,
  TipoTransaccion tipo = TipoTransaccion.gasto,
}) => Gasto(
  id: id,
  titulo: titulo,
  monto: monto,
  categoriaId: categoria,
  bolsilloId: bolsillo,
  fecha: fecha,
  tipo: tipo,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final repo = GastoRepositoryLocal();
  const bolsillo = Bolsillo(
    id: 'efectivo',
    nombre: 'Efectivo',
    saldoInicial: 30000,
  );
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'settings_onboarding_completado': true,
    }),
  );

  test(
    'edita el gasto en su ID y recalcula el bolsillo sin duplicarlo',
    () async {
      await repo.agregarBolsillo(bolsillo);
      final original = movimiento(
        '1',
        DateTime(2025, 12, 30),
        bolsillo: bolsillo.id,
      );
      await repo.agregarGasto(original);
      expect(saldoBolsillo(bolsillo, await repo.obtenerGastos()), 22000);
      final editado = original.copyWith(
        titulo: 'Compra ajustada',
        monto: 9500,
        categoriaId: 'transporte',
      );
      await repo.actualizarGasto(editado);

      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final persistidos = await GastoRepositoryLocal().obtenerGastos();
      expect(persistidos.single.id, original.id);
      expect(persistidos.single.toMap(), editado.toMap());
      expect(saldoBolsillo(bolsillo, persistidos), 20500);
      await expectLater(repo.agregarGasto(editado), throwsStateError);
    },
  );

  test(
    'edita un ingreso y al cambiar tipo o bolsillo cambia el saldo una vez',
    () async {
      await repo.agregarBolsillo(bolsillo);
      final ingreso = movimiento(
        '1',
        DateTime(2025, 12, 30),
        categoria: 'otros',
        bolsillo: bolsillo.id,
        tipo: TipoTransaccion.ingreso,
      );
      await repo.agregarGasto(ingreso);
      await repo.actualizarGasto(ingreso.copyWith(monto: 12000));
      expect(saldoBolsillo(bolsillo, await repo.obtenerGastos()), 42000);

      await repo.actualizarGasto(ingreso.copyWith(tipo: TipoTransaccion.gasto));
      expect(saldoBolsillo(bolsillo, await repo.obtenerGastos()), 22000);
      await repo.actualizarGasto(movimiento('1', ingreso.fecha, monto: 12000));
      expect(saldoBolsillo(bolsillo, await repo.obtenerGastos()), 30000);
      expect((await repo.obtenerGastos()).single.bolsilloId, isNull);
    },
  );

  test(
    'mover la fecha cruza el día, semana, mes y año sin cambiar el ID',
    () async {
      final ahora = DateTime(2025, 1, 7, 12);
      final calendario = PresupuestoSemanal(
        ahora: ahora,
        inicio: DiaSemana.domingo,
      );
      final estadisticas = EstadisticasCalculator();
      final insights = InsightsCalculator(
        ahora: ahora,
        inicio: DiaSemana.domingo,
      );
      final gasto = movimiento('1', ahora);
      await repo.agregarGasto(gasto);
      expect(calendario.gastadoEstaSemana(await repo.obtenerGastos()), 8000);

      await repo.actualizarGasto(
        gasto.copyWith(fecha: DateTime(2025, 1, 4, 23, 59)),
      );
      final enero = await repo.obtenerGastos();
      expect(calendario.gastadoEstaSemana(enero), 0);
      expect(insights.calcular(enero).gastoSemanaAnterior, 8000);
      expect(estadisticas.calcular(enero, 2025, 1).totalGastos, 8000);

      await repo.actualizarGasto(
        gasto.copyWith(fecha: DateTime(2024, 12, 31, 12)),
      );
      final diciembre = await repo.obtenerGastos();
      expect(diciembre.single.id, '1');
      expect(estadisticas.calcular(diciembre, 2025, 1).totalGastos, 0);
      expect(estadisticas.calcular(diciembre, 2024, 12).totalGastos, 8000);
      expect(insights.calcular(diciembre).gastoSemanaAnterior, 8000);

      await repo.eliminarGasto('1');
      expect((await repo.obtenerGastos()), isEmpty);
      expect(
        estadisticas.calcular(await repo.obtenerGastos(), 2024, 12).totalGastos,
        0,
      );
      await expectLater(repo.actualizarGasto(gasto), throwsStateError);
    },
  );

  test(
    'rechaza montos inválidos, fechas futuras y bolsillos inexistentes',
    () async {
      final gasto = movimiento('1', DateTime(2025, 12, 30));
      await repo.agregarGasto(gasto);
      for (final monto in [0.0, -120.0, double.nan, double.infinity]) {
        await expectLater(
          repo.actualizarGasto(gasto.copyWith(monto: monto)),
          throwsArgumentError,
        );
      }
      final hoy = DateTime.now();
      await expectLater(
        repo.actualizarGasto(
          gasto.copyWith(fecha: DateTime(hoy.year, hoy.month, hoy.day + 1)),
        ),
        throwsArgumentError,
      );
      await expectLater(
        repo.actualizarGasto(gasto.copyWith(bolsilloId: 'inventado')),
        throwsStateError,
      );
      expect((await repo.obtenerGastos()).single.toMap(), gasto.toMap());
    },
  );

  test('combina tipo, categoría, bolsillo, texto y fin de día inclusivo', () {
    final fin = DateTime(2025, 12, 31, 23, 59, 59, 999, 999);
    final coincidencia = movimiento('1', fin, bolsillo: 'efectivo');
    final datos = [
      coincidencia,
      coincidencia.copyWith(id: '2', bolsilloId: 'otro'),
      coincidencia.copyWith(id: '3', tipo: TipoTransaccion.ingreso),
      coincidencia.copyWith(id: '4', fecha: DateTime(2026)),
      coincidencia.copyWith(id: '5', categoriaId: 'otros'),
      coincidencia.copyWith(id: '6', titulo: 'Té'),
    ];
    final filtro = TransaccionFiltro(
      tipo: TipoTransaccion.gasto,
      categoriaId: 'comida',
      bolsilloId: 'efectivo',
      fechaDesde: DateTime(2025, 12, 31),
      fechaHasta: DateTime(2025, 12, 31),
      busqueda: ' CAFE ',
    );
    final aplicar = TransaccionFilter().aplicar;
    expect(aplicar(datos, filtro).map((g) => g.id), ['1']);
    expect(
      aplicar(datos, filtro.copyWith(limpiarBolsillo: true)).map((g) => g.id),
      ['1', '2'],
    );
    expect(aplicar(datos, TransaccionFiltro.vacio), datos);
  });

  testWidgets(
    'abre el editor desde el historial y pide confirmación para eliminar',
    (tester) async {
      final gasto = movimiento('1', DateTime(2025, 12, 30));
      await repo.agregarGasto(gasto);
      await tester.pumpWidget(
        const MonifyApp(
          initialSettings: AppSettings(onboardingCompletado: true),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> pulsar(Finder control) async {
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      final acciones = find.byTooltip('Acciones de Café de prueba');
      await tester.scrollUntilVisible(
        acciones,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await pulsar(acciones);
      await pulsar(find.text('Editar movimiento'));
      expect(find.text('Editar movimiento'), findsOneWidget);
      expect(find.text(Montos.paraEditar(gasto.monto)), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '9.500');
      final fecha = find.widgetWithText(ListTile, 'Fecha del movimiento');
      await tester.ensureVisible(fecha);
      await pulsar(fecha);
      final selector = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(selector.initialDate, DateTime(2025, 12, 30));
      expect(
        selector.lastDate.isBefore(DateTime.now().add(const Duration(days: 1))),
        isTrue,
      );
      Navigator.of(
        tester.element(find.byType(DatePickerDialog)),
      ).pop(DateTime(2025, 12, 29));
      await tester.pumpAndSettle();
      final guardar = find.text('Guardar cambios');
      await tester.ensureVisible(guardar);
      await pulsar(guardar);
      final editado = (await repo.obtenerGastos()).single;
      expect(editado.id, '1');
      expect(editado.monto, 9500);
      expect(editado.fecha, DateTime(2025, 12, 29));

      await tester.scrollUntilVisible(
        acciones,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await pulsar(acciones);
      await pulsar(find.text('Eliminar movimiento'));
      expect(find.textContaining('Café de prueba'), findsWidgets);
      await pulsar(find.text('Cancelar'));
      expect(await repo.obtenerGastos(), hasLength(1));
      await pulsar(acciones);
      await pulsar(find.text('Eliminar movimiento'));
      await pulsar(find.widgetWithText(FilledButton, 'Eliminar'));
      expect(await repo.obtenerGastos(), isEmpty);
    },
  );
}
