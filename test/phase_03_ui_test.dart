import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_gastos/core/theme/monify_palette.dart';
import 'package:lab_gastos/core/utils/formatos.dart';
import 'package:lab_gastos/features/gastos/models/app_settings.dart';
import 'package:lab_gastos/features/gastos/models/gasto.dart';
import 'package:lab_gastos/features/gastos/screens/bolsillos_screen.dart';
import 'package:lab_gastos/features/gastos/screens/estadisticas_screen.dart';
import 'package:lab_gastos/features/gastos/screens/metas_screen.dart';
import 'package:lab_gastos/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> startApp(
  WidgetTester tester, {
  TemaApp mode = TemaApp.claro,
  MonifyPalette palette = MonifyPalette.premium,
  Map<String, Object> preferences = const {},
}) async {
  SharedPreferences.setMockInitialValues({
    'settings_onboarding_completado': true,
    ...preferences,
  });
  await tester.pumpWidget(
    MonifyApp(
      initialSettings: AppSettings(
        onboardingCompletado: true,
        tema: mode,
        paleta: palette,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder destination(String title) =>
    find.widgetWithText(NavigationDestination, title);

Future<void> open(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('La navegación conserva Inicio y abre destinos reales', (
    tester,
  ) async {
    await startApp(tester);
    expect(find.text('Plata para Hoy'), findsOneWidget);

    await open(tester, destination('Bolsillos'));
    expect(find.byType(BolsillosScreen), findsOneWidget);
    await open(tester, find.byType(BackButton));

    await open(tester, destination('Metas'));
    expect(find.byType(MetasScreen), findsOneWidget);
    await open(tester, find.byType(BackButton));

    await open(tester, destination('Registrar'));
    expect(find.text('Guardar gasto'), findsOneWidget);
    await open(tester, find.byType(BackButton));

    await open(tester, destination('Más'));
    await open(tester, find.text('Estadísticas'));
    expect(find.byType(EstadisticasScreen), findsOneWidget);
    await open(tester, find.byType(BackButton));

    await tester.scrollUntilVisible(find.text('Registrar ingreso'), 190);
    await tester.drag(find.byType(ListView), const Offset(0, -140));
    await tester.pumpAndSettle();
    await open(tester, find.text('Registrar ingreso').hitTestable());
    expect(find.text('Guardar ingreso'), findsOneWidget);
  });

  for (final mode in [TemaApp.claro, TemaApp.oscuro]) {
    testWidgets(
      'Inicio en 320 dp y texto al 200 % con montos grandes ($mode)',
      (tester) async {
        tester.view.devicePixelRatio = 2;
        tester.view.physicalSize = const Size(640, 1280);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        const amount = 123456789012.0;
        final entry = Gasto(
          id: 'demo',
          titulo:
              'Movimiento ficticio con un nombre extenso para probar lectura',
          monto: amount,
          categoriaId: 'otros',
          fecha: DateTime.now(),
        );
        await startApp(
          tester,
          mode: mode,
          palette: MonifyPalette.midnight,
          preferences: {
            'gastos': jsonEncode([
              {'id': entry.id, ...entry.toMap()},
            ]),
          },
        );
        expect(
          Theme.of(tester.element(find.text('Plata para Hoy'))).brightness,
          mode == TemaApp.claro ? Brightness.light : Brightness.dark,
        );
        expect(find.text('Saldo general negativo'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(Formatos.moneda(amount)),
          170,
        );
        expect(find.text(Formatos.moneda(amount)), findsOneWidget);
        expect(tester.takeException(), isNull);

        await open(tester, find.byTooltip('Buscar movimientos'));
        await tester.enterText(find.byType(TextField), 'movimiento ficticio');
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(entry.titulo),
          170,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.text(entry.titulo), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Inicio explica presupuesto agotado y conserva su estado vacío', (
    tester,
  ) async {
    await startApp(tester);
    await tester.scrollUntilVisible(find.text('Aún no hay movimientos'), 200);
    expect(find.text('Agregar movimiento'), findsOneWidget);

    final entry = Gasto(
      id: 'demo',
      titulo: 'Mercado ficticio',
      monto: 35000,
      categoriaId: 'otros',
      fecha: DateTime.now(),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await startApp(
      tester,
      preferences: {
        'presupuesto_semanal': 35000.0,
        'gastos': jsonEncode([
          {'id': entry.id, ...entry.toMap()},
        ]),
      },
    );
    expect(find.text('Saldo negativo y presupuesto agotado'), findsOneWidget);
    expect(
      find.text('Estimación según tu saldo y los días restantes'),
      findsNothing,
    );
  });
  testWidgets(
    'El registro quita los errores a medida que se corrigen los campos',
    (tester) async {
      await startApp(tester);
      await open(tester, destination('Registrar'));
      final save = find.text('Guardar gasto');
      await open(tester, save);
      expect(find.text('Escribe el monto.'), findsOneWidget);
      expect(find.text('Escribe una descripción.'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '28500');
      await tester.pumpAndSettle();
      expect(find.text('Escribe el monto.'), findsNothing);
      expect(find.text('Escribe una descripción.'), findsOneWidget);

      await tester.enterText(fields.at(1), 'Compra ficticia');
      await tester.pumpAndSettle();
      expect(find.text('Escribe una descripción.'), findsNothing);
      await open(tester, save);
      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString('gastos')!) as List<dynamic>;
      expect(saved.single, containsPair('monto', 28500));
      expect(saved.single, containsPair('titulo', 'Compra ficticia'));
    },
  );

  testWidgets(
    'Las ocho paletas anuncian selección y tienen objetivos táctiles de 48 dp',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await startApp(tester);

        await open(tester, find.byTooltip('Abrir ajustes'));
        await open(tester, find.text('Personalización'));
        for (final palette in MonifyPalette.values) {
          final option = find.bySemanticsLabel('Paleta ${palette.label}');
          expect(option, findsOneWidget);
          final size = tester.getSize(option);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
          expect(
            tester
                .getSemantics(option)
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            palette == MonifyPalette.premium
                ? Tristate.isTrue
                : Tristate.isFalse,
          );
        }

        final emerald = find.bySemanticsLabel('Paleta Emerald');
        await tester.ensureVisible(emerald);
        await open(tester, emerald.hitTestable());
        expect(
          tester
              .getSemantics(emerald)
              .getSemanticsData()
              .flagsCollection
              .isSelected,
          Tristate.isTrue,
        );
      } finally {
        semantics.dispose();
      }
    },
  );
}
