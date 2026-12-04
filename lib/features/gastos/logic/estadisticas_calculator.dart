import '../../../core/utils/montos.dart';
import '../models/gasto.dart';

class EstadisticasMensuales {
  final double totalGastos;
  final double totalIngresos;
  final double ahorroNeto;
  final String? categoriaMayorGastoId;
  final double montoMayorCategoria;
  final List<MapEntry<String, double>> top3Categorias;
  final Map<String, double> gastosPorCategoria;

  const EstadisticasMensuales({
    required this.totalGastos,
    required this.totalIngresos,
    required this.ahorroNeto,
    required this.categoriaMayorGastoId,
    required this.montoMayorCategoria,
    required this.top3Categorias,
    required this.gastosPorCategoria,
  });
}

class EstadisticasCalculator {
  EstadisticasMensuales calcular(List<Gasto> gastos, int anio, int mes) {
    final delMes = gastos.where((g) {
      final fecha = g.fecha.toLocal();
      return fecha.year == anio && fecha.month == mes;
    }).toList();

    final soloGastos = delMes.where((g) => g.tipo == TipoTransaccion.gasto);
    final soloIngresos = delMes.where((g) => g.tipo == TipoTransaccion.ingreso);

    final totalGastos = Montos.suma(soloGastos.map((g) => g.monto));
    final totalIngresos = Montos.suma(soloIngresos.map((g) => g.monto));

    final centavosPorCategoria = <String, int>{};
    for (final g in soloGastos) {
      centavosPorCategoria.update(
        g.categoriaId,
        (s) => s + Montos.centavos(g.monto),
        ifAbsent: () => Montos.centavos(g.monto),
      );
    }

    final porCategoria = centavosPorCategoria.map(
      (id, monto) => MapEntry(id, Montos.desdeCentavos(monto)),
    );
    final ordenadas = porCategoria.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return EstadisticasMensuales(
      totalGastos: totalGastos,
      totalIngresos: totalIngresos,
      ahorroNeto: Montos.desdeCentavos(
        Montos.centavos(totalIngresos) - Montos.centavos(totalGastos),
      ),
      categoriaMayorGastoId: ordenadas.isNotEmpty ? ordenadas.first.key : null,
      montoMayorCategoria: ordenadas.isNotEmpty ? ordenadas.first.value : 0,
      top3Categorias: ordenadas.take(3).toList(),
      gastosPorCategoria: porCategoria,
    );
  }
}
