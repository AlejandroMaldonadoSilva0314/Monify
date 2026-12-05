import 'package:intl/intl.dart';

import 'montos.dart';

/// Utilidades de formateo para el mercado colombiano.
class Formatos {
  Formatos._();

  static final _monedaFormatter = NumberFormat.currency(
    locale: 'es_CO',
    symbol: '\$',
    decimalDigits: 0,
  );

  static final _monedaConCentavos = NumberFormat.currency(
    locale: 'es_CO',
    symbol: '\$',
    decimalDigits: 2,
  );

  static final _fechaFormatter = DateFormat("d 'de' MMMM, y", 'es_CO');

  /// Formatea un monto en COP. Ej: 15000 → "$ 15.000"
  static String moneda(double monto) {
    final centavos = Montos.centavos(monto);
    final formato = centavos % 100 == 0 ? _monedaFormatter : _monedaConCentavos;
    return formato.format(Montos.desdeCentavos(centavos));
  }

  /// Formatea una fecha en español colombiano. Ej: "14 de junio, 2026"
  static String fecha(DateTime dt) => _fechaFormatter.format(dt.toLocal());
}
