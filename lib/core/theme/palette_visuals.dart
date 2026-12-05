import 'package:flutter/material.dart';

import 'app_design_system.dart';
import 'monify_palette.dart';

@immutable
class PaletteVisuals extends ThemeExtension<PaletteVisuals> {
  const PaletteVisuals({required this.hero});

  factory PaletteVisuals.forPalette(MonifyPalette palette) {
    if (palette == MonifyPalette.premium) {
      return const PaletteVisuals(hero: AppGradients.hero);
    }

    return PaletteVisuals(
      hero: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: palette.swatches.map(_forWhiteText).toList(growable: false),
      ),
    );
  }

  final LinearGradient hero;

  static PaletteVisuals of(BuildContext context) =>
      Theme.of(context).extension<PaletteVisuals>() ??
      const PaletteVisuals(hero: AppGradients.hero);

  // Leave headroom for text on the subtle highlight layers of the dashboard.
  static Color _forWhiteText(Color color) {
    while (color.computeLuminance() > 0.125) {
      color = Color.lerp(color, AppColors.base900, 0.12)!;
    }
    return color;
  }

  @override
  PaletteVisuals copyWith({LinearGradient? hero}) =>
      PaletteVisuals(hero: hero ?? this.hero);

  @override
  PaletteVisuals lerp(covariant PaletteVisuals? other, double t) =>
      other == null
      ? this
      : PaletteVisuals(hero: LinearGradient.lerp(hero, other.hero, t)!);
}
