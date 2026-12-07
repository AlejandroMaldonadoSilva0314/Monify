<p align="center">
  <img src="docs/assets/monify-logo.png" alt="Logotipo oficial de Monify" width="280">
</p>

# Monify

**Tu dinero, bajo control.**

Monify es una aplicación móvil de gestión de finanzas personales orientada a jóvenes colombianos de 18 a 28 años. Ayuda a organizar ingresos, gastos, presupuestos y metas de ahorro para tomar decisiones financieras cotidianas.

Cuando los ingresos y gastos quedan dispersos entre efectivo, transferencias y anotaciones, es difícil saber cuánto se puede gastar antes de que termine la semana. Monify reúne los movimientos, el presupuesto y las metas en el dispositivo y muestra cuánto margen queda en pesos colombianos.

## Plata para Hoy

**Plata para Hoy** muestra en Inicio un estimado de cuánto se puede gastar cada día hasta que termine la semana financiera. Divide el saldo registrado entre los días restantes, incluido el día actual. Cuando hay un presupuesto semanal activo, usa el menor valor entre el saldo y lo que queda de ese presupuesto. Si el monto disponible se agota, el estimado es cero. El inicio de la semana se puede configurar en Ajustes.

## Funcionalidades

| Área | Funciones implementadas |
| --- | --- |
| Movimientos | Registrar, editar y eliminar ingresos y gastos. Consultar el historial, buscar por texto y aplicar filtros por tipo, fecha, categoría o bolsillo. Crear categorías personalizadas. |
| Presupuesto semanal | Definir el monto y el día de inicio de la semana. Consultar el gasto acumulado, el disponible y el estimado de Plata para Hoy. |
| Bolsillos y metas | Organizar dinero en bolsillos, consultar sus saldos, definir metas de ahorro y registrar abonos. |
| Fiados | Registrar cuentas por cobrar o por pagar, consultar su estado y marcarlas como pagadas. |
| Estadísticas y gastos hormiga | Consultar resúmenes y distribuciones por categoría. Identificar gastos pequeños con un umbral configurable. |
| Avisos financieros | Configurar avisos locales y un recordatorio para registrar movimientos. |
| Respaldos | Exportar un JSON y restaurar copias locales. La importación valida el archivo y evita duplicar registros idénticos. |
| Personalización | Elegir entre Premium, Aurora, Emerald, Sunset, Ruby, Ocean, Midnight y Lavender. Seleccionar Claro, Oscuro o Sistema de forma independiente. |

## Capturas

Capturas reales de la aplicación en Android con datos ficticios de demostración.

| Inicio | Plata para Hoy | Bolsillos |
| :---: | :---: | :---: |
| <img src="docs/assets/dashboard.webp" alt="Panel de Inicio con el resumen financiero" width="210"> | <img src="docs/assets/plata-para-hoy.webp" alt="Estimado de Plata para Hoy y presupuesto semanal" width="210"> | <img src="docs/assets/bolsillos.webp" alt="Bolsillos con sus saldos" width="210"> |

| Metas | Gastos hormiga | Personalización |
| :---: | :---: | :---: |
| <img src="docs/assets/metas.webp" alt="Metas de ahorro con indicadores de progreso" width="210"> | <img src="docs/assets/gastos-hormiga.webp" alt="Análisis de gastos hormiga" width="210"> | <img src="docs/assets/personalizacion.webp" alt="Selector de temas y apariencia" width="210"> |

## Tecnología y arquitectura

Monify utiliza **Flutter**, **Dart**, **Material 3** y **SharedPreferences**. Usa `intl` para formatos, `flutter_local_notifications` y `timezone` para notificaciones locales, y `file_picker`, `path_provider` y `share_plus` para el flujo de respaldo.

- [`lib/main.dart`](lib/main.dart) configura el arranque, la localización y la apariencia.
- [`lib/core/`](lib/core/) reúne la identidad visual, las paletas, componentes compartidos y utilidades de fechas y montos.
- [`lib/features/`](lib/features/) contiene las pantallas, modelos y repositorios por funcionalidad. El [módulo de gastos](lib/features/gastos/) concentra el almacenamiento local y la lógica de presupuesto, Plata para Hoy, estadísticas, avisos y respaldo.
- [`test/`](test/) reúne pruebas unitarias y de widgets, con archivos de respaldo ficticios para comprobar compatibilidad.

## Instalación y ejecución

Android es la plataforma actualmente implementada y validada. El código en Flutter permite evaluar una adaptación futura a otras plataformas. El entorno de referencia usa Flutter 3.44.2, Dart 3.12.2, JDK 17 y Android SDK API 36.

```sh
git clone https://github.com/AlejandroMaldonadoSilva0314/Monify.git
cd Monify
git switch feat/monify-development
flutter pub get
flutter devices
flutter run -d <id-del-dispositivo>
```

Usa un dispositivo Android con depuración USB o un emulador configurado. Los comandos seleccionan la rama de desarrollo, que contiene la versión documentada.

## Pruebas automatizadas

```sh
flutter analyze
flutter test
```

La suite cubre el cálculo de montos y presupuestos, los límites de la semana financiera, la edición y los filtros de movimientos, los gastos hormiga, los avisos, la restauración de respaldos y la personalización.

## Uso sin conexión y limitaciones

Los movimientos, presupuestos y preferencias se guardan en el dispositivo. El registro, los cálculos, las consultas y la exportación o restauración local funcionan sin conexión. El traslado de datos a otro dispositivo se hace mediante un respaldo JSON manual.

- Los avisos dependen de los permisos y de la configuración del sistema operativo. El recordatorio diario en segundo plano se comprobó en un emulador Android 16. La validación en un dispositivo físico y con TalkBack queda pendiente.
- Los saldos y el estimado diario dependen de los movimientos registrados por la persona.
- Los respaldos contienen los datos financieros en JSON. Se deben guardar en un lugar privado.
- La validación funcional se ha concentrado en Android.

## Visión futura

La evolución propuesta empieza con validación con personas, accesibilidad y estabilidad. Luego contempla escaneo de facturas con confirmación manual, un asistente que explique resultados de las reglas financieras, un modelo freemium y una posible expansión a iOS y otros dispositivos. Consulta la [hoja de ruta](docs/ROADMAP.md) para ver el alcance y las condiciones de cada etapa.

## Compatibilidad con instalaciones y respaldos anteriores

El proyecto se desarrolló inicialmente como **TuAhorroApp**. El `applicationId` y el namespace Android siguen siendo `com.tuahorro.app`, y el paquete interno de Dart sigue siendo `lab_gastos`. Se conservan los identificadores técnicos históricos de plataforma, las claves de SharedPreferences, los identificadores de los registros y los formatos de serialización. La restauración admite respaldos JSON de versiones 1 y 2, y las exportaciones usan la versión 2.

## Proyecto formativo SENA

- **Programa** · Tecnólogo en Análisis y Desarrollo de Software
- **Ficha** · 3174716
- **Centro de formación** · Corazón Llanero

- Iván Alejandro Maldonado Silva
- Jarvis Eduardo Alarcón Arias
- Juan Sebastián Pérez Ramírez
