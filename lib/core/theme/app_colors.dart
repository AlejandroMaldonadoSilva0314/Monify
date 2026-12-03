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

  LinearGradient get heroGradient => AppGradients.hero;

  LinearGradient get accentGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: _isDark
        ? [AppColors.surface100, AppColors.surface300]
        : [const Color(0xFF4F46E5), const Color(0xFF818CF8)],
  );

  LinearGradient get successGradient => AppGradients.success;

  Color get cardSurface => _isDark ? AppColors.surface100 : Colors.white;
  Color get cardBorder => _isDark
      ? Colors.white.withValues(alpha: 0.07)
      : Colors.black.withValues(alpha: 0.04);
  Color get subtleSurface =>
      _isDark ? AppColors.surface200 : AppColors.lightBackground;

  List<Color> get chartColors => _isDark
      ? [
          AppColors.primary,
          const Color(0xFFA855F7),
          const Color(0xFF22C55E),
          const Color(0xFFFFB86C),
          const Color(0xFFE879F9),
          const Color(0xFF67E8F9),
          AppColors.expense,
        ]
      : [
          AppColors.primary,
          const Color(0xFF4F46E5),
          const Color(0xFF059669),
          const Color(0xFFD97706),
          const Color(0xFF9333EA),
          const Color(0xFF0891B2),
          const Color(0xFFE11D48),
        ];
}
