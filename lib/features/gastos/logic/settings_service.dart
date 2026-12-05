import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/monify_palette.dart';
import '../data/almacen_local.dart';
import '../models/app_settings.dart';

class SettingsService {
  Future<AppSettings> cargar() => AlmacenLocal.usar(leer);

  static T _valor<T>(SharedPreferences prefs, String clave, T defecto) {
    final valor = prefs.get(clave);
    return valor is T ? valor : defecto;
  }

  static T _opcion<T>(
    SharedPreferences prefs,
    String clave,
    List<T> opciones,
    T defecto,
  ) {
    final indice = prefs.get(clave);
    return indice is int && indice >= 0 && indice < opciones.length
        ? opciones[indice]
        : defecto;
  }

  static AppSettings leer(SharedPreferences prefs) => AppSettings(
    paleta: MonifyPalette.fromId(prefs.get(AlmacenLocal.paleta)),
    moneda: _valor(prefs, AlmacenLocal.moneda, 'COP'),
    formatoFecha: _opcion(
      prefs,
      AlmacenLocal.formatoFecha,
      FormatoFecha.values,
      FormatoFecha.diaMesAnio,
    ),
    tema: _opcion(prefs, AlmacenLocal.tema, TemaApp.values, TemaApp.sistema),
    presupuestoSemanal: AlmacenLocal.leerPresupuesto(prefs),
    diaInicioSemana: _opcion(
      prefs,
      AlmacenLocal.diaInicio,
      DiaSemana.values,
      DiaSemana.lunes,
    ),
    notificacionesActivas: _valor(
      prefs,
      AlmacenLocal.notifActivas,
      _valor(prefs, AlmacenLocal.notifProgramada, false),
    ),
    horaRecordatorio: _valor(
      prefs,
      AlmacenLocal.notifHora,
      _valor(prefs, AlmacenLocal.notifHoraProgramada, 20),
    ),
    minutoRecordatorio: _valor(
      prefs,
      AlmacenLocal.notifMinuto,
      _valor(prefs, AlmacenLocal.notifMinutoProgramada, 0),
    ),
    onboardingCompletado: _valor(prefs, AlmacenLocal.onboarding, false),
  );

  Future<void> guardar(
    AppSettings s, {
    bool incluirApariencia = true,
    bool incluirPresupuesto = true,
  }) => AlmacenLocal.usar((prefs) async {
    if (incluirPresupuesto) {
      await AlmacenLocal.guardarPresupuesto(prefs, s.presupuestoSemanal);
    }
    final cambios = {
      AlmacenLocal.moneda: s.moneda,
      AlmacenLocal.formatoFecha: s.formatoFecha.index,
      if (incluirApariencia) AlmacenLocal.tema: s.tema.index,
      if (incluirApariencia) AlmacenLocal.paleta: s.paleta.id,
      AlmacenLocal.diaInicio: s.diaInicioSemana.index,
      AlmacenLocal.notifActivas: s.notificacionesActivas,
      AlmacenLocal.notifHora: s.horaRecordatorio,
      AlmacenLocal.notifMinuto: s.minutoRecordatorio,
      AlmacenLocal.onboarding: s.onboardingCompletado,
    };
    for (final fila in cambios.entries) {
      await AlmacenLocal.escribir(prefs, fila.key, fila.value);
    }
  });

  Future<void> guardarPaleta(MonifyPalette paleta) => AlmacenLocal.usar(
    (prefs) => AlmacenLocal.escribir(prefs, AlmacenLocal.paleta, paleta.id),
  );

  Future<void> guardarModo(TemaApp modo) => AlmacenLocal.usar(
    (prefs) => AlmacenLocal.escribir(prefs, AlmacenLocal.tema, modo.index),
  );

  Future<int> espacioUtilizado() => AlmacenLocal.usar((prefs) {
    var bytes = 0;
    for (final key in prefs.getKeys()) {
      final val = prefs.get(key);
      bytes += key.length;
      if (val is String) bytes += val.length;
      if (val is List<String>) bytes += val.fold(0, (s, e) => s + e.length);
      bytes += 8;
    }
    return bytes;
  });
}
