import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/montos.dart';

abstract final class AlmacenLocal {
  static const gastos = 'gastos';
  static const bolsillos = 'bolsillos';
  static const fiados = 'fiados';
  static const metas = 'metas_ahorro';
  static const categorias = 'categorias_custom';
  static const presupuesto = 'presupuesto_semanal';
  static const presupuestoAnterior = 'settings_presupuesto_semanal';
  static const moneda = 'settings_moneda';
  static const formatoFecha = 'settings_formato_fecha';
  static const paleta = 'active_theme_id';
  static const tema = 'settings_tema';
  static const diaInicio = 'settings_dia_inicio_semana';
  static const notifActivas = 'settings_notif_activas';
  static const notifHora = 'settings_notif_hora';
  static const notifMinuto = 'settings_notif_minuto';
  static const notifProgramada = 'notif_activado';
  static const notifHoraProgramada = 'notif_hora';
  static const notifMinutoProgramada = 'notif_minuto';
  static const avisos = 'settings_avisos_financieros';
  static const umbralHormiga = 'settings_umbral_hormiga';
  static const onboarding = 'settings_onboarding_completado';

  static const diarioRestauracion = 'monify_restore_pending_v1';
  static const colecciones = [gastos, bolsillos, fiados, metas, categorias];
  static const _restaurables = {
    umbralHormiga,
    avisos,
    ...colecciones,
    presupuesto,
    moneda,
    formatoFecha,
    paleta,
    tema,
    diaInicio,
    notifActivas,
    notifHora,
    notifMinuto,
    notifProgramada,
    notifHoraProgramada,
    notifMinutoProgramada,
  };

  static Future<void>? _cola;

  /// Serializa las operaciones que usan las claves locales en este isolate.
  static Future<T> usar<T>(
    FutureOr<T> Function(SharedPreferences) tarea,
  ) async {
    final anterior = _cola;
    final turno = Completer<void>();
    _cola = turno.future;
    try {
      if (anterior != null) await anterior;
      final prefs = await SharedPreferences.getInstance();
      await _recuperar(prefs);
      return await tarea(prefs);
    } finally {
      if (identical(_cola, turno.future)) _cola = null;
      turno.complete();
    }
  }

  static double leerPresupuesto(SharedPreferences prefs) {
    for (final clave in [presupuesto, presupuestoAnterior]) {
      final monto = prefs.get(clave);
      if (monto is num && monto >= 0 && Montos.valido(monto)) {
        return monto.toDouble();
      }
    }
    return 0;
  }

  static Future<void> guardarPresupuesto(
    SharedPreferences prefs,
    double monto,
  ) {
    if (!Montos.valido(monto) || monto < 0) {
      throw ArgumentError.value(monto, 'monto', 'Presupuesto inválido');
    }
    return escribir(prefs, presupuesto, monto);
  }

  static List<Map<String, dynamic>> leerFilas(
    SharedPreferences prefs,
    String clave,
  ) {
    final raw = prefs.getString(clave);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  }

  static Future<void> escribir(
    SharedPreferences prefs,
    String clave,
    Object? valor,
  ) async {
    try {
      final guardado = await switch (valor) {
        null => prefs.remove(clave),
        String s => prefs.setString(clave, s),
        int i => prefs.setInt(clave, i),
        double d => prefs.setDouble(clave, d),
        bool b => prefs.setBool(clave, b),
        _ => throw ArgumentError.value(valor, clave),
      };
      if (!guardado) throw StateError('No se pudo guardar la información.');
    } catch (_) {
      // La API legacy cambia su caché incluso si la escritura nativa falla.
      await prefs.reload();
      rethrow;
    }
  }

  /// Ejecutar dentro de [usar]. El diario contiene sólo el estado anterior de
  /// las claves cambiadas. Su eliminación marca una restauración confirmada.
  static Future<void> aplicarRespaldo(
    SharedPreferences prefs,
    Map<String, Object> cambios,
  ) async {
    if (cambios.isEmpty) return;
    assert(cambios.keys.every(_restaurables.contains));
    final anterior = {
      for (final clave in cambios.keys) clave: prefs.get(clave),
    };
    await escribir(prefs, diarioRestauracion, jsonEncode(anterior));
    try {
      for (final cambio in cambios.entries) {
        await escribir(prefs, cambio.key, cambio.value);
      }
      await escribir(prefs, diarioRestauracion, null);
    } catch (_) {
      try {
        await _revertir(prefs, anterior);
      } catch (_) {
        // Mantener el diario. La próxima operación volverá a intentar recuperarlo.
        throw const RestauracionPendiente();
      }
      rethrow;
    }
  }

  static Future<void> _recuperar(SharedPreferences prefs) async {
    final diario = prefs.get(diarioRestauracion);
    if (diario == null) return;
    try {
      final anterior = jsonDecode(diario as String) as Map<String, dynamic>;
      if (!anterior.keys.every(_restaurables.contains)) {
        throw const FormatException('Diario de restauración inválido.');
      }
      await _revertir(prefs, anterior);
    } catch (_) {
      throw const RestauracionPendiente();
    }
  }

  static Future<void> _revertir(
    SharedPreferences prefs,
    Map<String, Object?> anterior,
  ) async {
    for (final fila in anterior.entries) {
      await escribir(prefs, fila.key, fila.value);
    }
    await escribir(prefs, diarioRestauracion, null);
  }
}

class RestauracionPendiente implements Exception {
  const RestauracionPendiente();

  @override
  String toString() =>
      'Monify no pudo recuperar los datos anteriores. Vuelve a intentar la recuperación.';
}
