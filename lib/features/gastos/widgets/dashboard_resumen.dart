import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/palette_visuals.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/widgets/finance_components.dart';

class DashboardResumen extends StatelessWidget {
  const DashboardResumen({
    super.key,
    required this.ingresos,
    required this.gastos,
    required this.saldo,
    required this.plataParaHoy,
    required this.presupuestoSemanal,
    required this.gastadoSemana,
    required this.disponibleSemana,
    required this.diasRestantes,
    required this.onEditarPresupuesto,
  });

  final double ingresos;
  final double gastos;
  final double saldo;
  final double plataParaHoy;
  final double presupuestoSemanal;
  final double gastadoSemana;
  final double disponibleSemana;
  final int diasRestantes;
  final ValueChanged<double> onEditarPresupuesto;

  Future<void> _mostrarPresupuesto(BuildContext context) async {
    var texto = presupuestoSemanal > 0
        ? presupuestoSemanal.toStringAsFixed(0)
        : '';
    final valor = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Presupuesto semanal'),
        content: TextFormField(
          initialValue: texto,
          onChanged: (value) => texto = value,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Monto semanal (COP)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, double.tryParse(texto) ?? 0),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (valor != null && valor >= 0 && context.mounted) {
      onEditarPresupuesto(valor);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tienePresupuesto = presupuestoSemanal > 0;
    final agotado = tienePresupuesto && disponibleSemana <= 0;
    final deficit = saldo < 0;
    final estado = switch ((deficit, agotado)) {
      (true, true) => 'Saldo negativo y presupuesto agotado',
      (true, false) => 'Saldo general negativo',
      (false, true) => 'Presupuesto agotado',
      _ =>
        tienePresupuesto
            ? 'Disponible semanal repartido entre los días restantes'
            : 'Estimación según tu saldo y los días restantes',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: PaletteVisuals.of(context).hero,
            borderRadius: BorderRadius.circular(AppRadius.xxl),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.base,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.today_outlined,
                      color: Colors.white,
                      size: 19,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Plata para Hoy',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  Formatos.moneda(plataParaHoy),
                  style: theme.textTheme.displayLarge?.copyWith(
                    color: Colors.white,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (deficit || agotado) ...[
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Expanded(
                      child: Text(
                        estado,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Divider(height: 1, color: Colors.white.withValues(alpha: .36)),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Presupuesto semanal',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _mostrarPresupuesto(context),
                      tooltip: tienePresupuesto
                          ? 'Editar presupuesto'
                          : 'Definir presupuesto',
                      icon: Icon(
                        tienePresupuesto
                            ? Icons.edit_outlined
                            : Icons.add_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                if (tienePresupuesto) ...[
                  FinanceProgress(
                    value: gastadoSemana / presupuestoSemanal,
                    label: 'Presupuesto semanal usado',
                    color: Colors.white,
                    background: Colors.white.withValues(alpha: .27),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${Formatos.moneda(gastadoSemana)} de ${Formatos.moneda(presupuestoSemanal)} usados',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    diasRestantes == 1
                        ? 'Un día restante · hoy'
                        : '$diasRestantes días restantes · incluye hoy',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ] else
                  Text(
                    'Sin configurar',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        FinancePanel(
          child: FinanceMetricGroup(
            metrics: [
              FinanceMetric(
                label: 'Saldo total',
                value: Formatos.moneda(saldo),
                color: deficit ? cs.negativo : null,
              ),
              FinanceMetric(
                label: 'Ingresos',
                value: Formatos.moneda(ingresos),
                color: cs.positivo,
              ),
              FinanceMetric(
                label: 'Gastos',
                value: Formatos.moneda(gastos),
                color: cs.negativo,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
