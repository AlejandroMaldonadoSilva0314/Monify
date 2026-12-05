import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_gastos/core/utils/formatos.dart';
import 'package:lab_gastos/features/gastos/data/gasto_repository_local.dart';
import 'package:lab_gastos/features/gastos/logic/backup_service.dart';
import 'package:lab_gastos/features/gastos/logic/plata_para_hoy.dart';
import 'package:lab_gastos/features/gastos/logic/settings_service.dart';
import 'package:lab_gastos/features/gastos/models/app_settings.dart';
import 'package:lab_gastos/features/gastos/widgets/dashboard_resumen.dart';
import 'package:lab_gastos/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> respaldoV1() => {
  'version': 1,
  'fecha': '2026-12-03T16:00:00.000',
  'gastos': [
    {
      'id': 'mercado-demo',
      'titulo': 'Mercado ficticio',
      'monto': 24500,
      'categoria': 'comida',
      'fecha': '2026-12-03T15:00:00.000',
      'tipo': 'gasto',
    },
  ],
  'bolsillos': [],
  'fiados': [],
  'metas': [],
  'presupuestoSemanal': 125000,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final repo = GastoRepositoryLocal();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'Inicio y Ajustes leen el presupuesto histórico y el último valor de Inicio',
    () async {
      SharedPreferences.setMockInitialValues({
        'settings_presupuesto_semanal': 150000.0,
      });
      expect(await repo.obtenerPresupuestoSemanal(), 150000);
      await repo.guardarPresupuestoSemanal(75000);
      expect((await SettingsService().cargar()).presupuestoSemanal, 75000);
    },
  );

  test('Plata para Hoy está limitada por el saldo disponible', () {
    final calculo = PlataParaHoy(ahora: DateTime(2026, 12, 6));
    expect(calculo.calcular(saldo: 10000, disponibleSemanal: 30000), 10000);
    expect(calculo.calcular(saldo: -1000, disponibleSemanal: 30000), 0);
  });

  test(
    'Restaurar dos veces un respaldo con el mismo ID conserva un solo gasto',
    () async {
      final backup = BackupService(repo);
      await backup.importar(respaldoV1());
      await backup.importar(respaldoV1());
      expect(await repo.obtenerGastos(), hasLength(1));
    },
  );

  testWidgets('Registro interpreta puntos de miles como COP agrupados', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MonifyApp(initialSettings: AppSettings(onboardingCompletado: true)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Registrar'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '15.000');
    await tester.enterText(fields.at(1), 'Compra ficticia');
    await tester.tap(find.text('Guardar gasto'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('gastos')!) as List<dynamic>;
    expect(saved.single, containsPair('monto', 15000));
  });
  testWidgets(
    'el presupuesto cambia desde ambas pantallas y la semana elegida persiste',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'settings_presupuesto_semanal': 120000.0,
        'settings_onboarding_completado': true,
      });
      final repo = GastoRepositoryLocal();
      await tester.pumpWidget(
        const MonifyApp(
          initialSettings: AppSettings(onboardingCompletado: true),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> pulsar(Finder finder) async {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> presupuesto(String entrada) async {
        final campo = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        );
        await tester.enterText(campo, entrada);
        await pulsar(find.widgetWithText(FilledButton, 'Guardar'));
      }

      await pulsar(find.byTooltip('Editar presupuesto'));
      await presupuesto('150.000,50');
      expect(await repo.obtenerPresupuestoSemanal(), 150000.50);

      await pulsar(find.byTooltip('Abrir ajustes'));
      final tile = find.widgetWithText(ListTile, 'Presupuesto semanal');
      await tester.scrollUntilVisible(tile, 160);
      expect(
        find.descendant(
          of: tile,
          matching: find.text(Formatos.moneda(150000.50)),
        ),
        findsOneWidget,
      );
      await pulsar(tile);
      await presupuesto('210.000');
      expect(await repo.obtenerPresupuestoSemanal(), 210000);

      final inicio = find.widgetWithText(ListTile, 'Inicio de semana');
      await tester.scrollUntilVisible(inicio, 120);
      await pulsar(inicio);
      await pulsar(find.widgetWithText(SimpleDialogOption, 'Domingo'));
      expect(
        (await SettingsService().cargar()).diaInicioSemana,
        DiaSemana.domingo,
      );
      await pulsar(find.byType(BackButton));
      final dashboard = find.byType(DashboardResumen);
      expect(dashboard, findsOneWidget);
      expect(
        tester.widget<DashboardResumen>(dashboard).presupuestoSemanal,
        210000,
      );
    },
  );

  testWidgets('omitir el tutorial conserva un presupuesto existente', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'presupuesto_semanal': 93750.0});
    await tester.pumpWidget(const MonifyApp(initialSettings: AppSettings()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Omitir'));
    await tester.pumpAndSettle();
    expect((await SettingsService().cargar()).presupuestoSemanal, 93750);
    expect(find.text('Plata para Hoy'), findsOneWidget);
  });
}
