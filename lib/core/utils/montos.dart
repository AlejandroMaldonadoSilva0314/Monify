/// Entrada en formato colombiano. La aritmética usa centavos enteros y
/// conserva los valores double del almacenamiento histórico.
abstract final class Montos {
  static const maximoAdmitido = 9000000000000.0;
  static final _formato = RegExp(
    r'^(?:[0-9]+|[1-9][0-9]{0,2}(?:\.[0-9]{3})+)(?:,[0-9]{1,2})?$',
  );

  static double? interpretar(String entrada, {bool admiteNegativo = false}) {
    final texto = entrada.trim();
    final negativo = texto.startsWith('-');
    if (negativo && !admiteNegativo) return null;
    final absoluto = negativo ? texto.substring(1) : texto;
    if (!_formato.hasMatch(absoluto)) return null;
    final partes = absoluto.replaceAll('.', '').split(',');
    final pesos = int.tryParse(partes.first);
    if (pesos == null || pesos > maximoAdmitido) return null;
    final fraccion = partes.length == 2
        ? int.parse(partes.last.padRight(2, '0'))
        : 0;
    final unidades = pesos * 100 + fraccion;
    if (unidades > maximoAdmitido * 100) return null;
    return desdeCentavos(negativo ? -unidades : unidades);
  }

  static String? validar(
    String? valor, {
    bool admiteVacio = false,
    bool admiteCero = false,
    bool admiteNegativo = false,
  }) {
    if (admiteVacio && (valor ?? '').trim().isEmpty) return null;
    final monto = interpretar(valor ?? '', admiteNegativo: admiteNegativo);
    if (monto == null) return 'Usa un importe como 15.000 o 15.000,50.';
    if (!admiteCero && monto == 0) return 'El importe debe ser mayor a cero.';
    return null;
  }

  static bool valido(num monto) =>
      monto.isFinite && monto.abs() <= maximoAdmitido;
  static int centavos(double monto) => (monto * 100).round();
  static double desdeCentavos(int monto) => monto / 100;
  static double suma(Iterable<double> montos) =>
      desdeCentavos(montos.fold(0, (total, monto) => total + centavos(monto)));

  static String paraEditar(double monto) {
    final valor = centavos(monto);
    return (valor % 100 == 0
            ? monto.toStringAsFixed(0)
            : desdeCentavos(valor).toStringAsFixed(2))
        .replaceAll('.', ',');
  }
}
