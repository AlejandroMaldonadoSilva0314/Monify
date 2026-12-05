import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_gastos/core/theme/app_colors.dart';
import 'package:lab_gastos/core/theme/app_theme.dart';
import 'package:lab_gastos/core/theme/monify_palette.dart';
import 'package:lab_gastos/core/theme/palette_visuals.dart';
import 'package:lab_gastos/features/gastos/logic/settings_service.dart';
import 'package:lab_gastos/features/gastos/models/app_settings.dart';
import 'package:lab_gastos/features/gastos/screens/personalizacion_screen.dart';
import 'package:lab_gastos/features/gastos/widgets/appearance_scope.dart';
import 'package:lab_gastos/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

double contrast(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  return l1 > l2 ? (l1 + .05) / (l2 + .05) : (l2 + .05) / (l1 + .05);
}

void main() {
  test(
    'Conserva exactamente los ocho identificadores y resuelve entradas inválidas',
    () {
      expect(MonifyPalette.values.map((p) => p.id).toSet(), {
        'premium',
        'aurora',
        'emerald',
        'sunset',
        'ruby',
        'ocean',
        'midnight',
        'lavender',
      });
      for (final palette in MonifyPalette.values) {
        expect(MonifyPalette.fromId(palette.id), palette);
        expect(palette.swatches, hasLength(3));
      }
      for (final invalid in [null, '', 'invalid', 4]) {
        expect(MonifyPalette.fromId(invalid), MonifyPalette.premium);
      }
    },
  );

  test('Las 16 variantes cumplen contraste de texto, botones y semántica', () {
    final schemes = <ColorScheme>{};
    for (final palette in MonifyPalette.values) {
      for (final theme in [AppTheme.light(palette), AppTheme.dark(palette)]) {
        final cs = theme.colorScheme;
        schemes.add(cs);
        final hero = theme.extension<PaletteVisuals>()!.hero;
        for (final pair in [
          (cs.primary, cs.onPrimary),
          (cs.primaryContainer, cs.onPrimaryContainer),
          (cs.surface, cs.onSurface),
          (cs.surface, cs.onSurfaceVariant),
          (cs.surfaceContainerLowest, cs.positivo),
          (cs.surfaceContainerLowest, cs.negativo),
          (cs.surfaceContainerLowest, cs.alerta),
        ]) {
          expect(
            contrast(pair.$1, pair.$2),
            greaterThanOrEqualTo(4.5),
            reason: '${palette.id}: ${cs.brightness} ${pair.$1} / ${pair.$2}',
          );
        }
        for (var i = 1; i < hero.colors.length; i++) {
          for (var step = 0; step <= 10; step++) {
            final color = Color.lerp(
              hero.colors[i - 1],
              hero.colors[i],
              step / 10,
            )!;
            final highlight = Color.alphaBlend(
              Colors.white.withValues(alpha: .06),
              color,
            );
            expect(
              contrast(highlight, Colors.white),
              greaterThanOrEqualTo(4.5),
            );
          }
        }
      }
    }
    expect(schemes, hasLength(16));
  });

  test(
    'Lee preferencias históricas y cambia cada opción sin tocar las demás',
    () async {
      SharedPreferences.setMockInitialValues({
        'active_theme_id': 'ruby',
        'settings_tema': 1,
        'settings_moneda': 'USD',
        'settings_presupuesto_semanal': 137000.0,
        'settings_onboarding_completado': true,
      });
      final service = SettingsService();
      final initial = await service.cargar();
      expect(initial.paleta, MonifyPalette.ruby);
      expect(initial.tema, TemaApp.oscuro);
      await service.guardarPaleta(MonifyPalette.aurora);
      expect((await service.cargar()).tema, TemaApp.oscuro);
      await service.guardarModo(TemaApp.claro);
      await service.guardar(
        initial.copyWith(moneda: 'EUR'),
        incluirApariencia: false,
      );

      final preferences = await SharedPreferences.getInstance();
      await preferences.reload();
      final restored = await SettingsService().cargar();
      expect(restored.paleta, MonifyPalette.aurora);
      expect(restored.tema, TemaApp.claro);
      expect(restored.moneda, 'EUR');
      expect(restored.presupuestoSemanal, 137000);
      expect(restored.onboardingCompletado, isTrue);

      SharedPreferences.setMockInitialValues({
        'active_theme_id': 12,
        'settings_tema': -1,
      });
      final fallback = await service.cargar();
      expect(fallback.paleta, MonifyPalette.premium);
      expect(fallback.tema, TemaApp.sistema);
    },
  );

  for (final palette in MonifyPalette.values) {
    testWidgets('${palette.label}: claro, oscuro y Sistema', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final service = SettingsService();
      await tester.pumpWidget(const MonifyApp(initialSettings: AppSettings()));
      await tester.pumpAndSettle();
      final onboarding = find.text('Bienvenido a Monify');
      final opener = tester.element(onboarding);
      final controls = AppearanceScope.of(opener);
      await controls.selectPalette(palette);
      await tester.pumpAndSettle();

      for (final mode in TemaApp.values) {
        await controls.selectMode(mode);
        await tester.pumpAndSettle();
        final scheme = Theme.of(tester.element(onboarding)).colorScheme;
        final expected = mode == TemaApp.oscuro
            ? AppTheme.dark(palette)
            : AppTheme.light(palette);
        expect(scheme, expected.colorScheme);
        expect(AppearanceScope.of(tester.element(onboarding)).palette, palette);
        expect((await service.cargar()).tema, mode);
      }
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(onboarding)).colorScheme,
        AppTheme.dark(palette).colorScheme,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MonifyApp(initialSettings: await service.cargar()),
      );
      await tester.pumpAndSettle();
      expect(AppearanceScope.of(tester.element(onboarding)).palette, palette);
      expect(
        Theme.of(tester.element(onboarding)).colorScheme,
        AppTheme.dark(palette).colorScheme,
      );
    });
  }

  testWidgets(
    'Ajustes aplica la paleta desde Personalización y actualiza su ruta anterior',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'settings_onboarding_completado': true,
      });
      await tester.pumpWidget(
        MonifyApp(initialSettings: await SettingsService().cargar()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Más'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ajustes'));
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Personalización'));
      await tester.tap(find.text('Personalización'));
      await tester.pumpAndSettle();
      final page = find.byType(PersonalizacionScreen);
      final finder = find.text('Aurora');
      await tester.tap(finder);
      await tester.pumpAndSettle();
      expect(find.text('Tema activo · Aurora'), findsOneWidget);
      expect(
        Theme.of(tester.element(page)).colorScheme,
        AppTheme.light(MonifyPalette.aurora).colorScheme,
      );
      expect((await SettingsService().cargar()).paleta, MonifyPalette.aurora);

      Navigator.of(tester.element(page)).pop();
      await tester.pumpAndSettle();
      expect(find.text('Aurora'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Personalización admite ancho reducido y texto al 200 %', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 580));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    for (final palette in [
      MonifyPalette.sunset,
      MonifyPalette.midnight,
      MonifyPalette.lavender,
    ]) {
      await tester.pumpWidget(
        AppearanceScope(
          palette: palette,
          mode: TemaApp.oscuro,
          selectPalette: (_) async {},
          selectMode: (_) async {},
          child: MaterialApp(
            theme: AppTheme.dark(palette),
            home: const PersonalizacionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Lavender'), 240);
      expect(find.text('Lavender'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
