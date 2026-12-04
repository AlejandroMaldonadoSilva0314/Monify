import '../models/bolsillo.dart';
import '../models/gasto.dart';

double saldoBolsillo(Bolsillo bolsillo, Iterable<Gasto> movimientos) {
  var saldo = bolsillo.saldoInicial;
  for (final movimiento in movimientos.where(
    (gasto) => gasto.bolsilloId == bolsillo.id,
  )) {
    saldo += movimiento.tipo == TipoTransaccion.ingreso
        ? movimiento.monto
        : -movimiento.monto;
  }
  return saldo;
}
