import '../../../core/utils/fecha_civil.dart';
import '../../../core/utils/montos.dart';
import '../models/app_settings.dart';
import '../models/gasto.dart';
import 'semana_financiera.dart';

class ResumenGastosHormiga {
  const ResumenGastosHormiga({
    required this.movimientos,
    required this.totalCentavos,
    required this.totalAnterior,
    required this.hayDatosAnteriores,
    required this.categorias,
  });

  final List<Gasto> movimientos;
  final int totalCentavos;
  final double totalAnterior;
  final bool hayDatosAnteriores;
  final List<MapEntry<String, double>> categorias;

  double get total => Montos.desdeCentavos(totalCentavos);
  double get promedio => movimientos.isEmpty ? 0 : total / movimientos.length;

  double reduccion(int porcentaje) =>
      Montos.desdeCentavos(totalCentavos * porcentaje ~/ 100);
}

class GastosHormiga {
  static const umbralInicial = 10000.0;

  ResumenGastosHormiga calcular(
    Iterable<Gasto> gastos, {
    required double umbral,
    required DiaSemana inicio,
    required DateTime ahora,
  }) {
    if (!Montos.valido(umbral) || Montos.centavos(umbral) <= 0) {
      throw ArgumentError.value(umbral, 'umbral');
    }
    final semana = SemanaFinanciera(ahora: ahora, inicio: inicio);
    final finComparacion = FechaCivil.dia(
      semana.inicioAnterior,
      semana.diasTranscurridos,
    );
    final finHoy = FechaCivil.dia(ahora, 1);
    final tope = Montos.centavos(umbral);
    final actuales = <Gasto>[];
    final categorias = <String, int>{};
    var total = 0;
    var totalAnterior = 0;
    var datosAnteriores = false;

    for (final gasto in gastos) {
      if (gasto.tipo != TipoTransaccion.gasto || !Montos.valido(gasto.monto)) {
        continue;
      }
      final monto = Montos.centavos(gasto.monto);
      if (monto <= 0) continue;
      if (semana.contieneAnterior(gasto.fecha) &&
          gasto.fecha.isBefore(finComparacion)) {
        datosAnteriores = true;
        if (monto <= tope) totalAnterior += monto;
      } else if (semana.contieneActual(gasto.fecha) &&
          gasto.fecha.isBefore(finHoy) &&
          monto <= tope) {
        actuales.add(gasto);
        total += monto;
        categorias.update(
          gasto.categoriaId,
          (anterior) => anterior + monto,
          ifAbsent: () => monto,
        );
      }
    }

    final ordenadas = categorias.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    actuales.sort((a, b) => b.fecha.compareTo(a.fecha));
    return ResumenGastosHormiga(
      movimientos: actuales,
      totalCentavos: total,
      totalAnterior: Montos.desdeCentavos(totalAnterior),
      hayDatosAnteriores: datosAnteriores,
      categorias: [
        for (final categoria in ordenadas)
          MapEntry(categoria.key, Montos.desdeCentavos(categoria.value)),
      ],
    );
  }
}
