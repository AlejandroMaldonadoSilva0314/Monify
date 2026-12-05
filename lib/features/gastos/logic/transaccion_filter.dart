import '../../../core/utils/fecha_civil.dart';
import '../models/gasto.dart';
import '../models/transaccion_filtro.dart';

class TransaccionFilter {
  List<Gasto> aplicar(List<Gasto> gastos, TransaccionFiltro filtro) {
    if (!filtro.estaActivo) return gastos;
    final consulta = _normalizar(filtro.busqueda ?? '');
    final inicio = filtro.fechaDesde;
    final fin = filtro.fechaHasta;
    final desde = inicio == null ? null : FechaCivil.dia(inicio);
    final hasta = fin == null ? null : FechaCivil.dia(fin, 1);

    return gastos.where((g) {
      if (filtro.tipo != null && g.tipo != filtro.tipo) return false;
      if (filtro.categoriaId != null && g.categoriaId != filtro.categoriaId) {
        return false;
      }
      if (filtro.bolsilloId != null && g.bolsilloId != filtro.bolsilloId) {
        return false;
      }
      if (desde != null && g.fecha.isBefore(desde)) return false;
      if (hasta != null && !g.fecha.isBefore(hasta)) return false;
      return consulta.isEmpty || _normalizar(g.titulo).contains(consulta);
    }).toList();
  }

  String _normalizar(String texto) => texto
      .trim()
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll(RegExp('[úü]'), 'u');
}
