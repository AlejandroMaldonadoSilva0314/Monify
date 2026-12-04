import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/montos.dart';
import '../data/almacen_local.dart';
import '../models/avisos_config.dart';
import 'gastos_hormiga.dart';

abstract final class PreferenciasAnalisis {
  static bool umbralValido(Object? valor) =>
      valor is num &&
      Montos.valido(valor) &&
      Montos.centavos(valor.toDouble()) > 0;

  static double leerUmbral(SharedPreferences prefs) {
    final dato = prefs.get(AlmacenLocal.umbralHormiga);
    return umbralValido(dato)
        ? (dato as num).toDouble()
        : GastosHormiga.umbralInicial;
  }

  static Future<double> umbral() => AlmacenLocal.usar(leerUmbral);

  static Future<void> guardarUmbral(double valor) {
    if (!umbralValido(valor)) throw ArgumentError.value(valor, 'umbral');
    return AlmacenLocal.usar(
      (prefs) =>
          AlmacenLocal.escribir(prefs, AlmacenLocal.umbralHormiga, valor),
    );
  }

  static AvisosConfig leerAvisos(SharedPreferences prefs) {
    final raw = prefs.get(AlmacenLocal.avisos);
    if (raw is String) {
      try {
        return AvisosConfig.fromMap(jsonDecode(raw));
      } on FormatException {
        return const AvisosConfig();
      }
    }
    return const AvisosConfig();
  }

  static Future<AvisosConfig> avisos() => AlmacenLocal.usar(leerAvisos);

  static Future<void> guardarAvisos(AvisosConfig config) => AlmacenLocal.usar(
    (prefs) => AlmacenLocal.escribir(
      prefs,
      AlmacenLocal.avisos,
      jsonEncode(config.toMap()),
    ),
  );
}
