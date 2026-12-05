import '../../../core/utils/montos.dart';
import '../models/bolsillo.dart';
import '../models/gasto.dart';

double saldoBolsillo(Bolsillo bolsillo, Iterable<Gasto> movimientos) {
  var saldo = Montos.centavos(bolsillo.saldoInicial);
  for (final movimiento in movimientos.where(
    (gasto) => gasto.bolsilloId == bolsillo.id,
  )) {
    saldo += movimiento.tipo == TipoTransaccion.ingreso
        ? Montos.centavos(movimiento.monto)
        : -Montos.centavos(movimiento.monto);
  }
  return Montos.desdeCentavos(saldo);
}
