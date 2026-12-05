import '../../../core/utils/montos.dart';
import '../models/app_settings.dart';
import '../models/gasto.dart';
import 'semana_financiera.dart';

class InsightResult {
  final String? categoriaMayorId;
  final double montoCategoriaMayor;
  final double promedioDiario;
  final double gastoSemanaActual;
  final double gastoSemanaAnterior;
  final double porcentajeCambio;
  final List<String> mensajes;

  const InsightResult({
    required this.categoriaMayorId,
    required this.montoCategoriaMayor,
    required this.promedioDiario,
    required this.gastoSemanaActual,
    required this.gastoSemanaAnterior,
    required this.porcentajeCambio,
    required this.mensajes,
  });
}

class InsightsCalculator {
  InsightsCalculator({
    DateTime? ahora,
    DiaSemana inicio = DiaSemana.lunes,
    this.nombreCategoria,
  }) : _semana = SemanaFinanciera(ahora: ahora, inicio: inicio);

  final SemanaFinanciera _semana;
  final String Function(String id)? nombreCategoria;

  InsightResult calcular(List<Gasto> todosLosGastos) {
    final gastos = todosLosGastos.where((g) => g.tipo == TipoTransaccion.gasto);
    final semanaActual = gastos.where((g) => _semana.contieneActual(g.fecha));
    final semanaAnterior = gastos.where(
      (g) => _semana.contieneAnterior(g.fecha),
    );
    final totalActual = Montos.suma(semanaActual.map((g) => g.monto));
    final totalAnterior = Montos.suma(semanaAnterior.map((g) => g.monto));

    final porCategoria = <String, int>{};
    for (final g in semanaActual) {
      porCategoria.update(
        g.categoriaId,
        (acumulado) => acumulado + Montos.centavos(g.monto),
        ifAbsent: () => Montos.centavos(g.monto),
      );
    }
    String? categoriaMayorId;
    var mayorEnCentavos = 0;
    for (final e in porCategoria.entries) {
      if (e.value > mayorEnCentavos) {
        mayorEnCentavos = e.value;
        categoriaMayorId = e.key;
      }
    }

    final montoMayor = Montos.desdeCentavos(mayorEnCentavos);
    final promedio = totalActual / _semana.diasTranscurridos;

    double porcentaje = 0;
    if (totalAnterior > 0) {
      porcentaje = ((totalActual - totalAnterior) / totalAnterior) * 100;
    }

    final mensajes = <String>[];
    if (categoriaMayorId != null) {
      final nombre =
          nombreCategoria?.call(categoriaMayorId) ?? categoriaMayorId;
      mensajes.add('Tu mayor gasto fue ${nombre.toLowerCase()}.');
    }
    if (totalAnterior > 0) {
      if (porcentaje < 0) {
        mensajes.add(
          'Reduciste tus gastos un ${porcentaje.abs().toStringAsFixed(0)}%.',
        );
      } else if (porcentaje > 0) {
        mensajes.add(
          'Gastaste ${porcentaje.toStringAsFixed(0)}% más que la semana pasada.',
        );
      } else {
        mensajes.add('Gastaste igual que la semana pasada.');
      }
    }
    if (categoriaMayorId != null && totalActual > 0) {
      final nombre =
          nombreCategoria?.call(categoriaMayorId) ?? categoriaMayorId;
      final porcentajeCategoria = (montoMayor / totalActual * 100)
          .toStringAsFixed(0);
      mensajes.add(
        '$nombre representa el $porcentajeCategoria% de tus gastos.',
      );
    }
    if (semanaActual.isEmpty && semanaAnterior.isEmpty) {
      mensajes.add('Registra gastos para ver tus insights.');
    }

    return InsightResult(
      categoriaMayorId: categoriaMayorId,
      montoCategoriaMayor: montoMayor,
      promedioDiario: promedio,
      gastoSemanaActual: totalActual,
      gastoSemanaAnterior: totalAnterior,
      porcentajeCambio: porcentaje,
      mensajes: mensajes,
    );
  }
}
