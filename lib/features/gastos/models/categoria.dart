import 'package:flutter/material.dart';

enum TipoCategoria { ingreso, gasto, ambos }

class Categoria {
  final String id;
  final String nombre;
  final TipoCategoria tipo;
  final int iconoCodePoint;
  final bool esPredeterminada;

  const Categoria({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.iconoCodePoint,
    this.esPredeterminada = false,
  });

  IconData get icono => _iconosPorCodigo[iconoCodePoint] ?? _iconoGenerico;

  Categoria copyWith({
    String? nombre,
    TipoCategoria? tipo,
    int? iconoCodePoint,
  }) {
    return Categoria(
      id: id,
      nombre: nombre ?? this.nombre,
      tipo: tipo ?? this.tipo,
      iconoCodePoint: iconoCodePoint ?? this.iconoCodePoint,
      esPredeterminada: esPredeterminada,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'tipo': tipo.name,
      'iconoCodePoint': iconoCodePoint,
      'esPredeterminada': esPredeterminada,
    };
  }

  factory Categoria.fromMap(String id, Map<String, dynamic> map) {
    return Categoria(
      id: id,
      nombre: map['nombre'] as String,
      tipo: TipoCategoria.values.byName(map['tipo'] as String),
      iconoCodePoint: map['iconoCodePoint'] as int,
      esPredeterminada: map['esPredeterminada'] as bool? ?? false,
    );
  }

  static const List<Categoria> predeterminadas = [
    Categoria(
      id: 'comida',
      nombre: 'Comida',
      tipo: TipoCategoria.gasto,
      iconoCodePoint: 0xe532, // restaurant_outlined
      esPredeterminada: true,
    ),
    Categoria(
      id: 'transporte',
      nombre: 'Transporte',
      tipo: TipoCategoria.gasto,
      iconoCodePoint: 0xe1d5, // directions_bus_outlined
      esPredeterminada: true,
    ),
    Categoria(
      id: 'servicios',
      nombre: 'Servicios',
      tipo: TipoCategoria.ambos,
      iconoCodePoint: 0xef6b, // receipt_long_outlined
      esPredeterminada: true,
    ),
    Categoria(
      id: 'entretenimiento',
      nombre: 'Entretenimiento',
      tipo: TipoCategoria.gasto,
      iconoCodePoint: 0xe404, // movie_outlined
      esPredeterminada: true,
    ),
    Categoria(
      id: 'salud',
      nombre: 'Salud',
      tipo: TipoCategoria.gasto,
      iconoCodePoint: 0xe399, // local_hospital_outlined
      esPredeterminada: true,
    ),
    Categoria(
      id: 'educacion',
      nombre: 'Educación',
      tipo: TipoCategoria.gasto,
      iconoCodePoint: 0xe559, // school_outlined
      esPredeterminada: true,
    ),
    Categoria(
      id: 'otros',
      nombre: 'Otros',
      tipo: TipoCategoria.ambos,
      iconoCodePoint: 0xe148, // category_outlined
      esPredeterminada: true,
    ),
  ];

  static const _iconoGenerico = IconData(0xe148, fontFamily: 'MaterialIcons');

  // Estos códigos ya se guardan en las categorías personalizadas.
  static const iconosDisponibles = [
    IconData(0xe532, fontFamily: 'MaterialIcons'),
    IconData(0xe1d5, fontFamily: 'MaterialIcons'),
    IconData(0xef6b, fontFamily: 'MaterialIcons'),
    IconData(0xe404, fontFamily: 'MaterialIcons'),
    IconData(0xe399, fontFamily: 'MaterialIcons'),
    IconData(0xe559, fontFamily: 'MaterialIcons'),
    _iconoGenerico,
    IconData(0xe59c, fontFamily: 'MaterialIcons'),
    IconData(0xe88a, fontFamily: 'MaterialIcons'),
    IconData(0xe84f, fontFamily: 'MaterialIcons'),
    IconData(0xe263, fontFamily: 'MaterialIcons'),
    IconData(0xea65, fontFamily: 'MaterialIcons'),
    IconData(0xe8cc, fontFamily: 'MaterialIcons'),
    IconData(0xe86c, fontFamily: 'MaterialIcons'),
    IconData(0xe2bd, fontFamily: 'MaterialIcons'),
    IconData(0xe54e, fontFamily: 'MaterialIcons'),
    IconData(0xe87d, fontFamily: 'MaterialIcons'),
    IconData(0xef63, fontFamily: 'MaterialIcons'),
    IconData(0xe227, fontFamily: 'MaterialIcons'),
    IconData(0xe8e8, fontFamily: 'MaterialIcons'),
  ];

  static final _iconosPorCodigo = {
    for (final icono in iconosDisponibles) icono.codePoint: icono,
  };
}
