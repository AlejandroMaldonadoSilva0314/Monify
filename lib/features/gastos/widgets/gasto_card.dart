import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/widgets/finance_components.dart';
import '../models/categoria.dart';
import '../models/gasto.dart';

class GastoCard extends StatelessWidget {
  const GastoCard({
    super.key,
    required this.gasto,
    required this.categorias,
    this.onEliminar,
  });

  final Gasto gasto;
  final List<Categoria> categorias;
  final VoidCallback? onEliminar;

  Future<void> _confirmarEliminar(BuildContext context) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar movimiento'),
        content: Text('Se eliminará «${gasto.titulo}».'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar == true && context.mounted) onEliminar?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final categoria = categorias
        .where((c) => c.id == gasto.categoriaId)
        .firstOrNull;
    final ingreso = gasto.tipo == TipoTransaccion.ingreso;
    final color = ingreso ? cs.positivo : cs.negativo;
    final monto = '${ingreso ? '+' : '−'}${Formatos.moneda(gasto.monto)}';

    return FinancePanel(
      radius: AppRadius.lg,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: ingreso ? cs.positivoContainer : cs.negativoContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Icon(
                categoria?.icono ?? Icons.category_outlined,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final ladoALado =
                    constraints.maxWidth >=
                    MediaQuery.textScalerOf(context).scale(195);
                final descripcion = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.xs,
                  children: [
                    Text(gasto.titulo, style: theme.textTheme.titleSmall),
                    Text(
                      '${categoria?.nombre ?? gasto.categoriaId} · ${Formatos.fecha(gasto.fecha)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                );
                final importe = Text(
                  monto,
                  textAlign: ladoALado ? TextAlign.end : TextAlign.start,
                  semanticsLabel:
                      '${ingreso ? 'Ingreso' : 'Gasto'} ${Formatos.moneda(gasto.monto)}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                );
                return Flex(
                  direction: ladoALado ? Axis.horizontal : Axis.vertical,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.sm,
                  children: [
                    if (ladoALado)
                      Expanded(child: descripcion)
                    else
                      descripcion,
                    if (ladoALado) Flexible(child: importe) else importe,
                  ],
                );
              },
            ),
          ),
          if (onEliminar != null)
            IconButton(
              tooltip: 'Eliminar movimiento',
              icon: const Icon(Icons.more_vert_rounded),
              onPressed: () => _confirmarEliminar(context),
            ),
        ],
      ),
    );
  }
}
