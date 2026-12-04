import 'dart:math' as math;

import '../../../core/utils/montos.dart';
import '../models/app_settings.dart';
import 'semana_financiera.dart';

class PlataParaHoy {
  PlataParaHoy({DateTime? ahora, DiaSemana inicio = DiaSemana.lunes})
    : semana = SemanaFinanciera(ahora: ahora, inicio: inicio);

  final SemanaFinanciera semana;

  int get diasRestantes => semana.diasRestantes;

  /// Reparte el saldo utilizable sin excederlo, incluso al mostrar centavos.
  /// La app actual carece de un indicador de reserva por bolsillo.
  double calcular({
    required double saldo,
    double? disponibleSemanal,
    double saldoReservado = 0,
  }) {
    final disponible =
        Montos.centavos(saldo) - math.max(0, Montos.centavos(saldoReservado));
    final utilizable = disponibleSemanal == null
        ? disponible
        : math.min(disponible, Montos.centavos(disponibleSemanal));
    return Montos.desdeCentavos(math.max(0, utilizable) ~/ diasRestantes);
  }
}
