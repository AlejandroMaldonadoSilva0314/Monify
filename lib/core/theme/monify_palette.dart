import 'package:flutter/material.dart';

enum MonifyPalette {
  premium('Premium', 0xFF5B21B6, [0xFF4A0E8F, 0xFF7C3AED, 0xFF1C1C1E]),
  aurora('Aurora', 0xFF0369A1, [0xFF1E3A5F, 0xFF06B6D4, 0xFF6D28D9]),
  emerald('Emerald', 0xFF047857, [0xFF065F46, 0xFF0D9488, 0xFF1E3A8A]),
  sunset('Sunset', 0xFFEA580C, [0xFFEA580C, 0xFFF43F5E, 0xFFDB2777]),
  ruby('Ruby', 0xFF9D174D, [0xFF881337, 0xFFA21CAF, 0xFF6B21A8]),
  ocean('Ocean', 0xFF1D4ED8, [0xFF1E3A8A, 0xFF2563EB, 0xFF0891B2]),
  midnight('Midnight', 0xFF4B5563, [0xFF1C1C1E, 0xFF374151, 0xFF4C1D95]),
  lavender('Lavender', 0xFF7C3AED, [0xFFA855F7, 0xFF7C3AED, 0xFF1D4ED8]);

  const MonifyPalette(this.label, this._seed, this._swatches);

  final String label;
  final int _seed;
  final List<int> _swatches;

  String get id => name;
  Color get seed => Color(_seed);
  List<Color> get swatches => _swatches.map(Color.new).toList(growable: false);

  static MonifyPalette fromId(Object? id) =>
      values.firstWhere((palette) => palette.id == id, orElse: () => premium);
}
