enum TipoAviso {
  presupuestoAgotado(
    'Presupuesto agotado',
    'Revisa los gastos de tu semana en Monify.',
  ),
  metaAlcanzada('Meta alcanzada', 'Una meta llegó a su objetivo de ahorro.'),
  presupuestoCerca(
    'Presupuesto próximo a agotarse',
    'Ya usaste al menos el 80 % del presupuesto semanal.',
  ),
  metaCerca(
    'Meta próxima a completarse',
    'Una meta alcanzó al menos el 80 % de su objetivo.',
  ),
  resumen(
    'Resumen semanal disponible',
    'Consulta el gasto de la semana anterior en Insights.',
  );

  const TipoAviso(this.titulo, this.mensaje);

  final String titulo;
  final String mensaje;
}

class AvisosConfig {
  const AvisosConfig({
    this.tipos = const {},
    this.inicioSilencio = 22 * 60,
    this.finSilencio = 8 * 60,
  });

  final Set<TipoAviso> tipos;
  final int inicioSilencio;
  final int finSilencio;

  bool permite(int minutoDelDia) {
    if (inicioSilencio == finSilencio) return true;
    final enSilencio = inicioSilencio < finSilencio
        ? minutoDelDia >= inicioSilencio && minutoDelDia < finSilencio
        : minutoDelDia >= inicioSilencio || minutoDelDia < finSilencio;
    return !enSilencio;
  }

  AvisosConfig copyWith({
    Set<TipoAviso>? tipos,
    int? inicioSilencio,
    int? finSilencio,
  }) => AvisosConfig(
    tipos: tipos ?? this.tipos,
    inicioSilencio: inicioSilencio ?? this.inicioSilencio,
    finSilencio: finSilencio ?? this.finSilencio,
  );

  Map<String, Object> toMap() => {
    'tipos': [
      for (final tipo in TipoAviso.values)
        if (tipos.contains(tipo)) tipo.name,
    ],
    'inicioSilencio': inicioSilencio,
    'finSilencio': finSilencio,
  };

  factory AvisosConfig.fromMap(Object? datos) {
    if (datos is Map<String, dynamic>) {
      final nombres = datos['tipos'];
      final inicio = datos['inicioSilencio'];
      final fin = datos['finSilencio'];
      if (nombres is List &&
          inicio is int &&
          fin is int &&
          inicio >= 0 &&
          inicio < 1440 &&
          fin >= 0 &&
          fin < 1440) {
        final tipos = {
          for (final tipo in TipoAviso.values)
            if (nombres.contains(tipo.name)) tipo,
        };
        if (tipos.length == nombres.length) {
          return AvisosConfig(
            tipos: tipos,
            inicioSilencio: inicio,
            finSilencio: fin,
          );
        }
      }
    }
    throw const FormatException('Configuración de avisos inválida.');
  }
}
