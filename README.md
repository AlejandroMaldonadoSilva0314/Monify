# Monify

**Tu dinero, bajo control.** Monify es una aplicación Android para registrar movimientos, organizar el dinero y seguir metas de ahorro. Los datos se guardan en el dispositivo.

## Funcionalidades

- Registro, búsqueda y filtros de ingresos y gastos, con categorías personalizadas.
- Presupuesto semanal, cálculo de «Plata para Hoy», estadísticas e insights.
- Bolsillos, metas de ahorro y registro de fiados por cobrar o pagar.
- Recordatorios locales y respaldo e importación en JSON.
- Onboarding guiado y ocho paletas desde Ajustes → Personalización. El color se guarda por separado de la apariencia clara, oscura o del sistema.

## Desarrollo en Android

El proyecto utiliza Flutter, Dart, Material 3 y SharedPreferences. El entorno validado de referencia usa Flutter 3.44.2, Dart 3.12.2, JDK 17 y Android SDK API 36. Abre un emulador Android o conecta un dispositivo con depuración USB antes de ejecutar la aplicación.

```sh
flutter pub get
flutter devices
flutter run -d <id-del-dispositivo>
```

Para verificar los cambios y obtener un APK debug:

```sh
flutter analyze
flutter test
flutter build apk --debug
```

## Estado

La Fase 02 integra la personalización de color sobre la identidad de Monify. El APK debug es el artefacto de validación local.
