import 'package:flutter/material.dart';

import 'app_design_system.dart';

export 'app_design_system.dart';

// Extension methods on ColorScheme for semantic tokens (ingresos, gastos, etc.)
// The static color constants live in AppColors (app_design_system.dart).
extension ColorSchemeTokens on ColorScheme {
  bool get _isDark => brightness == Brightness.dark;

  Color get positivo => _isDark ? AppColors.success : AppColors.incomeLight;
  Color get positivoContainer =>
      _isDark ? const Color(0xFF052E16) : const Color(0xFFE8F8EF);

  Color get negativo => _isDark ? AppColors.expense : AppColors.expenseLight;
  Color get negativoContainer =>
      _isDark ? const Color(0xFF4A1E31) : const Color(0xFFFCE7EE);

  Color get ahorro => _isDark ? AppColors.accent1 : const Color(0xFF3B6AE8);
  Color get alerta =>
      _isDark ? const Color(0xFFFFB86C) : const Color(0xFF9A5309);

  Color get onAccentSurface => Colors.white;

  Color get cardSurface => surfaceContainerLowest;
  Color get cardBorder => _isDark
      ? Colors.white.withValues(alpha: 0.07)
      : Colors.black.withValues(alpha: 0.04);
  Color get subtleSurface => surfaceContainerLow;

  List<Color> get chartColors => [
    primary,
    tertiary,
    ahorro,
    alerta,
    positivo,
    secondary,
    negativo,
  ];
}
