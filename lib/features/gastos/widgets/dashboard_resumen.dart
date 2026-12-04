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
      spacing: AppSpacing.md,
      children: [
        FinancePanel(
          padding: EdgeInsets.zero,
          radius: AppRadius.xxl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: PaletteVisuals.of(context).hero,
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
                    spacing: AppSpacing.xs,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'Plata para Hoy',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        Formatos.moneda(plataParaHoy),
                        style: theme.textTheme.displayLarge?.copyWith(
                          color: Colors.white,
                          fontSize: 46,
                          letterSpacing: -1.6,
                          height: 1.12,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.sm,
                        children: [
                          if (deficit || agotado)
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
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
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Presupuesto semanal',
                            style: theme.textTheme.titleSmall,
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
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    if (tienePresupuesto) ...[
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: FinanceProgress(
                          value: gastadoSemana / presupuestoSemanal,
                          label: 'Presupuesto semanal usado',
                          color: agotado ? cs.negativo : cs.primary,
                          thickness: 7,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.xs,
                        children: [
                          Text(
                            '${Formatos.moneda(gastadoSemana)} de ${Formatos.moneda(presupuestoSemanal)}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            diasRestantes == 1
                                ? 'Último día'
                                : '$diasRestantes días restantes',
                            semanticsLabel: diasRestantes == 1
                                ? 'Último día'
                                : '$diasRestantes días restantes, incluido hoy',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ] else
                      Text(
                        'Sin configurar',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        FinancePanel(
          color: cs.surfaceContainerLow,
          radius: AppRadius.lg,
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
