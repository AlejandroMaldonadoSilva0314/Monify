import 'dart:convert';

import '../../../core/utils/montos.dart';
import '../data/almacen_local.dart';
import '../models/app_settings.dart';
import '../models/avisos_config.dart';
import '../models/gasto.dart';
import '../models/meta_ahorro.dart';
import 'presupuesto_semanal.dart';

class AvisoFinanciero {
  const AvisoFinanciero(this.tipo, this.periodo);
  final TipoAviso tipo;
  final String periodo;

  String get clave => '${tipo.name}:$periodo';
}

String _diaId(DateTime fecha) => '${fecha.year}-${fecha.month}-${fecha.day}';

class EvaluadorAvisos {
  List<AvisoFinanciero> evaluar({
    required DateTime ahora,
    required AvisosConfig config,
    required DiaSemana inicio,
    required double presupuesto,
    required List<Gasto> gastos,
    required List<MetaAhorro> metas,
  }) {
    final hoy = ahora.toLocal();
    if (!config.permite(hoy.hour * 60 + hoy.minute) || config.tipos.isEmpty) {
      return [];
    }
    final calculo = PresupuestoSemanal(ahora: hoy, inicio: inicio);
    final periodo = _diaId(calculo.semana.inicioActual);
    final limite = Montos.centavos(presupuesto);
    final consumo = Montos.centavos(calculo.gastadoEstaSemana(gastos));
    final candidatos = <AvisoFinanciero>[
      if (limite > 0 && consumo >= limite)
        AvisoFinanciero(TipoAviso.presupuestoAgotado, periodo),
      if (limite > 0 && consumo < limite && consumo * 5 >= limite * 4)
        AvisoFinanciero(TipoAviso.presupuestoCerca, periodo),
    ];

    for (final meta in metas) {
      final objetivo = Montos.centavos(meta.montoObjetivo);
      final ahorrado = Montos.centavos(meta.montoActual);
      if (objetivo <= 0) continue;
      if (ahorrado >= objetivo) {
        candidatos.add(AvisoFinanciero(TipoAviso.metaAlcanzada, meta.id));
      } else if (!meta.completada && ahorrado * 5 >= objetivo * 4) {
        candidatos.add(AvisoFinanciero(TipoAviso.metaCerca, meta.id));
      }
    }
    if (config.tipos.contains(TipoAviso.resumen) &&
        gastos.any(
          (gasto) =>
              gasto.tipo == TipoTransaccion.gasto &&
              calculo.semana.contieneAnterior(gasto.fecha),
        )) {
      candidatos.add(
        AvisoFinanciero(
          TipoAviso.resumen,
          _diaId(calculo.semana.inicioAnterior),
        ),
      );
    }
    return candidatos
        .where((aviso) => config.tipos.contains(aviso.tipo))
        .toList()
      ..sort((a, b) => a.tipo.index.compareTo(b.tipo.index));
  }
}

class EntregasAvisos {
  static const _clave = 'monify_avisos_enviados';
  static const limiteDiario = 2;

  static Map<String, String> _leer(String? raw) => raw == null
      ? {}
      : (jsonDecode(raw) as Map<String, dynamic>).cast<String, String>();

  /// Reserva el evento antes de notificar para evitar duplicados en reentradas
  /// y reinicios. La hora y las condiciones se comprueban cada vez en la app.
  Future<List<AvisoFinanciero>> reservar(
    List<AvisoFinanciero> candidatos,
    DateTime ahora,
  ) => AlmacenLocal.usar((prefs) async {
    final diario = _leer(prefs.getString(_clave));
    final hoy = _diaId(ahora.toLocal());
    var cupo = limiteDiario - diario.values.where((dia) => dia == hoy).length;
    final seleccionados = <AvisoFinanciero>[];
    for (final candidato in candidatos) {
      if (cupo <= 0) break;
      if (diario.containsKey(candidato.clave)) continue;
      diario[candidato.clave] = hoy;
      seleccionados.add(candidato);
      cupo--;
    }
    if (seleccionados.isNotEmpty) {
      await AlmacenLocal.escribir(prefs, _clave, jsonEncode(diario));
    }
    return seleccionados;
  });

  Future<void> liberar(AvisoFinanciero aviso) =>
      AlmacenLocal.usar((prefs) async {
        final diario = _leer(prefs.getString(_clave));
        if (diario.remove(aviso.clave) != null) {
          await AlmacenLocal.escribir(prefs, _clave, jsonEncode(diario));
        }
      });
}
