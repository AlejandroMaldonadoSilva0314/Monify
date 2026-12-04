import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/theme/monify_palette.dart';
import '../../../core/utils/montos.dart';
import '../data/almacen_local.dart';
import '../models/app_settings.dart';
import 'avisos_config.dart';
import '../models/bolsillo.dart';
import '../models/categoria.dart';
import '../models/fiado.dart';
import '../models/gasto.dart';
import '../models/meta_ahorro.dart';

/// Esquema 1 de Monify y esquema 2 con categorías y preferencias.
class Respaldo {
  static const versionActual = 2;
  static const secciones = {
    AlmacenLocal.gastos: 'gastos',
    AlmacenLocal.bolsillos: 'bolsillos',
    AlmacenLocal.fiados: 'fiados',
    AlmacenLocal.metas: 'metas',
    AlmacenLocal.categorias: 'categoriasPersonalizadas',
  };

  final Map<String, List<Map<String, dynamic>>> filas;
  final Map<String, Object> ajustes;

  Respaldo._(this.filas, this.ajustes);

  factory Respaldo.leer(Map<String, dynamic> datos) {
    final version = datos['version'];
    if (version is! int || (version != 1 && version != versionActual)) {
      throw const FormatException('Versión de respaldo incompatible.');
    }
    if (version == versionActual || datos.containsKey('fecha')) {
      _fecha(datos['fecha'], 'Fecha de exportación');
    }

    final seccionesLeidas = <String, List<Map<String, dynamic>>>{};
    for (final seccion in secciones.entries) {
      if (version == 1 && seccion.key == AlmacenLocal.categorias) continue;
      final lista = datos[seccion.value];
      if (lista is! List) {
        throw FormatException('Falta la lista ${seccion.value}.');
      }
      final ids = <String>{};
      seccionesLeidas[seccion.key] = [
        for (final fila in lista) _leerFila(seccion.key, fila, ids),
      ];
    }

    final ajustes = <String, Object>{
      AlmacenLocal.presupuesto: _monto(
        datos['presupuestoSemanal'],
        'Presupuesto semanal',
      ),
      if (version == versionActual) ..._leerPreferencias(datos['preferencias']),
    };
    return Respaldo._(seccionesLeidas, ajustes);
  }

  static Map<String, dynamic> _leerFila(
    String clave,
    Object? valor,
    Set<String> ids,
  ) {
    final fila = _objeto(valor, secciones[clave]!);
    final id = _texto(fila['id'], 'Identificador en ${secciones[clave]}');
    if (!ids.add(id)) {
      throw FormatException(
        'Identificador duplicado en ${secciones[clave]}: $id.',
      );
    }
    return normalizarFila(clave, fila);
  }

  /// Usa los mismos modelos que el repositorio. Los campos opcionales de las
  /// versiones anteriores se comparan con los valores efectivos del modelo.
  static Map<String, dynamic> normalizarFila(
    String clave,
    Map<String, dynamic> fila,
  ) {
    final id = fila['id'] as String;
    final campo = '${secciones[clave]} ($id)';
    final Map<String, dynamic> canonica;
    switch (clave) {
      case AlmacenLocal.gastos:
        _texto(fila['titulo'], campo);
        _monto(fila['monto'], campo, positivo: true);
        _texto(fila['categoria'], campo);
        _fecha(fila['fecha'], campo);
        if (fila['tipo'] != null) {
          _enum(fila['tipo'], TipoTransaccion.values, campo);
        }
        if (fila['bolsilloId'] != null) _texto(fila['bolsilloId'], campo);
        canonica = Gasto.fromMap(id, fila).toMap();
      case AlmacenLocal.bolsillos:
        _texto(fila['nombre'], campo);
        _monto(fila['saldoInicial'] ?? 0, campo, admiteNegativo: true);
        canonica = Bolsillo.fromMap(id, fila).toMap();
      case AlmacenLocal.fiados:
        _texto(fila['nombre'], campo);
        _monto(fila['monto'], campo, positivo: true);
        _fecha(fila['fecha'], campo);
        _enum(fila['tipo'], TipoFiado.values, campo);
        _booleano(fila['pagado'] ?? false, campo);
        if (fila['nota'] != null && fila['nota'] is! String) {
          throw FormatException('Nota inválida en $campo.');
        }
        canonica = Fiado.fromMap(id, fila).toMap();
      case AlmacenLocal.metas:
        _texto(fila['nombre'], campo);
        _monto(fila['montoObjetivo'], campo, positivo: true);
        _monto(fila['montoActual'] ?? 0, campo);
        _fecha(fila['fechaCreacion'], campo);
        _booleano(fila['completada'] ?? false, campo);
        canonica = MetaAhorro.fromMap(id, fila).toMap();
      case AlmacenLocal.categorias:
        _texto(fila['nombre'], campo);
        _enum(fila['tipo'], TipoCategoria.values, campo);
        _entero(fila['iconoCodePoint'], 0, 0x10ffff, campo);
        if (_booleano(fila['esPredeterminada'] ?? false, campo) ||
            Categoria.predeterminadas.any((c) => c.id == id)) {
          throw FormatException(
            'La categoría $id coincide con una categoría de Monify.',
          );
        }
        canonica = Categoria.fromMap(id, fila).toMap();
      default:
        throw StateError('Sección no prevista.');
    }
    return {'id': id, ...canonica};
  }

  static Map<String, dynamic> preferenciasDe(AppSettings s) => {
    'moneda': s.moneda,
    'formatoFecha': s.formatoFecha.name,
    'paleta': s.paleta.id,
    'apariencia': s.tema.name,
    'diaInicioSemana': s.diaInicioSemana.name,
    'notificacionesActivas': s.notificacionesActivas,
    'horaRecordatorio': s.horaRecordatorio,
    'minutoRecordatorio': s.minutoRecordatorio,
  };

  static Map<String, Object> _leerPreferencias(Object? valor) {
    final prefs = _objeto(valor, 'Preferencias');
    final moneda = _texto(prefs['moneda'], 'Moneda');
    if (!AppSettings.monedas.contains(moneda)) {
      throw const FormatException('Moneda inválida.');
    }
    final paleta = _texto(prefs['paleta'], 'Paleta');
    if (!MonifyPalette.values.any((item) => item.id == paleta)) {
      throw const FormatException('Paleta inválida.');
    }
    return {
      AlmacenLocal.moneda: moneda,
      AlmacenLocal.formatoFecha: _enum(
        prefs['formatoFecha'],
        FormatoFecha.values,
        'Formato de fecha',
      ).index,
      AlmacenLocal.paleta: paleta,
      AlmacenLocal.tema: _enum(
        prefs['apariencia'],
        TemaApp.values,
        'Apariencia',
      ).index,
      AlmacenLocal.diaInicio: _enum(
        prefs['diaInicioSemana'],
        DiaSemana.values,
        'Inicio de semana',
      ).index,
      AlmacenLocal.notifActivas: _booleano(
        prefs['notificacionesActivas'],
        'Recordatorios',
      ),
      AlmacenLocal.notifHora: _entero(
        prefs['horaRecordatorio'],
        0,
        23,
        'Hora de recordatorio',
      ),
      AlmacenLocal.notifMinuto: _entero(
        prefs['minutoRecordatorio'],
        0,
        59,
        'Minuto de recordatorio',
      ),
      if (prefs.containsKey('umbralGastosHormiga'))
        AlmacenLocal.umbralHormiga: _monto(
          prefs['umbralGastosHormiga'],
          'Umbral de gastos hormiga',
          positivo: true,
        ),
      if (prefs.containsKey('avisosFinancieros'))
        AlmacenLocal.avisos: jsonEncode(
          AvisosConfig.fromMap(prefs['avisosFinancieros']).toMap(),
        ),
    };
  }

  static bool iguales(
    String clave,
    Map<String, dynamic> a,
    Map<String, dynamic> b,
  ) {
    final izquierda = normalizarFila(clave, a);
    final derecha = normalizarFila(clave, b);
    // Una fecha con zona y una fecha local pueden designar el mismo instante.
    for (final campo in ['fecha', 'fechaCreacion']) {
      if (izquierda.containsKey(campo) && derecha.containsKey(campo)) {
        final original = DateTime.parse(izquierda[campo] as String);
        final entrante = DateTime.parse(derecha[campo] as String);
        if (original.isAtSameMomentAs(entrante)) {
          derecha[campo] = izquierda[campo];
        }
      }
    }
    return mapEquals(izquierda, derecha);
  }

  static Map<String, dynamic> _objeto(Object? valor, String campo) {
    if (valor is Map<String, dynamic>) return valor;
    throw FormatException('$campo debe ser un objeto JSON.');
  }

  static String _texto(Object? valor, String campo) {
    if (valor is String && valor.trim().isNotEmpty) return valor;
    throw FormatException('Texto inválido en $campo.');
  }

  static double _monto(
    Object? valor,
    String campo, {
    bool positivo = false,
    bool admiteNegativo = false,
  }) {
    if (valor is num &&
        Montos.valido(valor) &&
        (admiteNegativo || valor >= 0) &&
        (!positivo || Montos.centavos(valor.toDouble()) > 0)) {
      return valor.toDouble();
    }
    throw FormatException('Monto inválido en $campo.');
  }

  static bool _booleano(Object? valor, String campo) {
    if (valor is bool) return valor;
    throw FormatException('Valor inválido en $campo.');
  }

  static int _entero(Object? valor, int min, int max, String campo) {
    if (valor is int && valor >= min && valor <= max) return valor;
    throw FormatException('Número inválido en $campo.');
  }

  static T _enum<T extends Enum>(
    Object? valor,
    List<T> opciones,
    String campo,
  ) {
    for (final opcion in opciones) {
      if (opcion.name == valor) return opcion;
    }
    throw FormatException('Opción inválida en $campo.');
  }

  static final _iso = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.\d{1,6})?(?:Z|[+-](\d{2}):?(\d{2}))?$',
  );

  static void _fecha(Object? valor, String campo) {
    final match = valor is String ? _iso.firstMatch(valor) : null;
    if (match != null) {
      int parte(int i) => int.parse(match.group(i) ?? '0');
      final dia = DateTime.utc(parte(1), parte(2), parte(3));
      if (dia.year == parte(1) &&
          dia.month == parte(2) &&
          dia.day == parte(3) &&
          parte(4) < 24 &&
          parte(5) < 60 &&
          parte(6) < 60 &&
          parte(7) < 24 &&
          parte(8) < 60 &&
          DateTime.tryParse(valor as String) != null) {
        return;
      }
    }
    throw FormatException('Fecha inválida en $campo.');
  }
}
