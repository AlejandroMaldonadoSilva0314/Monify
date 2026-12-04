import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/monify_palette.dart';
import 'core/monify_brand.dart';
import 'features/gastos/data/gasto_repository_local.dart';
import 'features/gastos/logic/notificacion_service.dart';
import 'features/gastos/logic/settings_service.dart';
import 'features/gastos/models/app_settings.dart';
import 'features/gastos/screens/lista_gastos_screen.dart';
import 'features/gastos/screens/onboarding_screen.dart';
import 'features/gastos/widgets/appearance_scope.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificacionService().init();
  final settings = await SettingsService().cargar();
  runApp(MonifyApp(initialSettings: settings));
}

class MonifyApp extends StatefulWidget {
  const MonifyApp({super.key, required this.initialSettings});

  final AppSettings initialSettings;

  @override
  State<MonifyApp> createState() => _MonifyAppState();
}

class _MonifyAppState extends State<MonifyApp> {
  late AppSettings _settings;
  final _repository = GastoRepositoryLocal();
  final _settingsService = SettingsService();
  late ThemeData _lightTheme;
  late ThemeData _darkTheme;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
    _rebuildThemes();
  }

  ThemeMode get _themeMode {
    switch (_settings.tema) {
      case TemaApp.claro:
        return ThemeMode.light;
      case TemaApp.oscuro:
        return ThemeMode.dark;
      case TemaApp.sistema:
        return ThemeMode.system;
    }
  }

  void _rebuildThemes() {
    _lightTheme = AppTheme.light(_settings.paleta);
    _darkTheme = AppTheme.dark(_settings.paleta);
  }

  Future<void> _selectPalette(MonifyPalette palette) async {
    if (_settings.paleta == palette) return;
    setState(() {
      _settings = _settings.copyWith(paleta: palette);
      _rebuildThemes();
    });
    await _settingsService.guardarPaleta(palette);
  }

  Future<void> _selectMode(TemaApp mode) async {
    if (_settings.tema == mode) return;
    setState(() => _settings = _settings.copyWith(tema: mode));
    await _settingsService.guardarModo(mode);
  }

  void _updateOtherSettings(AppSettings settings) {
    setState(() {
      _settings = settings.copyWith(
        paleta: _settings.paleta,
        tema: _settings.tema,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: MonifyBrand.name,
      debugShowCheckedModeBanner: false,
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: _themeMode,
      themeAnimationDuration:
          (MediaQuery.maybeOf(context)?.disableAnimations ??
              WidgetsBinding
                  .instance
                  .platformDispatcher
                  .accessibilityFeatures
                  .disableAnimations)
          ? Duration.zero
          : AppAnimations.medium,
      themeAnimationCurve: Curves.easeInOut,
      builder: (context, child) => AppearanceScope(
        palette: _settings.paleta,
        mode: _settings.tema,
        selectPalette: _selectPalette,
        selectMode: _selectMode,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.systemBars(Theme.of(context).brightness),
          child: child!,
        ),
      ),
      home: _settings.onboardingCompletado
          ? ListaGastosScreen(
              repository: _repository,
              onSettingsChanged: _updateOtherSettings,
            )
          : OnboardingScreen(
              repository: _repository,
              onCompleted: _updateOtherSettings,
            ),
    );
  }
}
