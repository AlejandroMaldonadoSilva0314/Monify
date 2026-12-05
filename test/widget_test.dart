import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_gastos/features/gastos/logic/settings_service.dart';
import 'package:lab_gastos/features/gastos/screens/lista_gastos_screen.dart';
import 'package:lab_gastos/features/gastos/screens/onboarding_screen.dart';
import 'package:lab_gastos/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Arranca con el onboarding y recuerda que se completó',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      const notifications = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final messenger = tester.binding.defaultBinaryMessenger;
      var initializationCount = 0;
      messenger.setMockMethodCallHandler(notifications, (call) async {
        expectSync(call.method, 'initialize');
        initializationCount++;
        return true;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(notifications, null),
      );

      app.main();
      await tester.pumpAndSettle();

      expect(initializationCount, 1);
      final onboarding = find.byType(OnboardingScreen);
      expect(onboarding, findsOneWidget);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
        'Monify',
      );
      expect(find.textContaining('Tu dinero, bajo control.'), findsOneWidget);
      expect(find.text('Bienvenido a Monify'), findsOneWidget);
      expect(find.byType(ListaGastosScreen), findsNothing);
      expect(
        Localizations.localeOf(tester.element(onboarding)),
        const Locale('es', 'CO'),
      );
      expect((await SettingsService().cargar()).onboardingCompletado, isFalse);

      await tester.tap(find.widgetWithText(TextButton, 'Omitir'));
      await tester.pumpAndSettle();

      expect((await SettingsService().cargar()).onboardingCompletado, isTrue);
      expect(find.byType(ListaGastosScreen), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Aún no hay movimientos'), 200);
      expect(find.text('Aún no hay movimientos'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      app.main();
      await tester.pumpAndSettle();

      expect(initializationCount, 2);
      expect(onboarding, findsNothing);
      await tester.scrollUntilVisible(find.text('Aún no hay movimientos'), 200);
      expect(find.text('Aún no hay movimientos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );
}
