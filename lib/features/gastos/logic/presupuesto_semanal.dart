import 'dart:math' as math;

import '../../../core/utils/montos.dart';
import '../models/app_settings.dart';
import '../models/gasto.dart';
import 'semana_financiera.dart';

class PresupuestoSemanal {
  PresupuestoSemanal({DateTime? ahora, DiaSemana inicio = DiaSemana.lunes})
    : semana = SemanaFinanciera(ahora: ahora, inicio: inicio);

  final SemanaFinanciera semana;

  double gastadoEstaSemana(List<Gasto> gastos) => Montos.suma(
    gastos
        .where(
          (gasto) =>
              gasto.tipo == TipoTransaccion.gasto &&
              semana.contieneActual(gasto.fecha),
        )
        .map((gasto) => gasto.monto),
  );

  double disponible({
    required double presupuesto,
    required List<Gasto> gastos,
  }) => restante(presupuesto: presupuesto, gastado: gastadoEstaSemana(gastos));

  static double restante({
    required double presupuesto,
    required double gastado,
  }) => Montos.desdeCentavos(
    math.max(0, Montos.centavos(presupuesto) - Montos.centavos(gastado)),
  );
}
