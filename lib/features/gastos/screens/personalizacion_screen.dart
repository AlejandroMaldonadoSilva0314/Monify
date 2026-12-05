import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/monify_palette.dart';
import '../../../core/theme/palette_visuals.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/widgets/finance_components.dart';
import '../models/app_settings.dart';
import '../widgets/appearance_scope.dart';

class PersonalizacionScreen extends StatelessWidget {
  const PersonalizacionScreen({super.key});

  Future<void> _apply(
    BuildContext context,
    Future<void> Function() change,
  ) async {
    try {
      await change();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La opción se aplicó, pero no se pudo guardar.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appearance = AppearanceScope.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Personalización')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.base,
          AppSpacing.sm,
          AppSpacing.base,
          AppSpacing.xl,
        ),
        children: [
          FinancePanel(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.md,
              children: [
                FinanceHeading('Tema activo · ${appearance.palette.label}'),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final mode in TemaApp.values)
                      ChoiceChip(
                        label: Text(AppSettings(tema: mode).temaLabel),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        selected: appearance.mode == mode,
                        onSelected: (selected) {
                          if (selected) {
                            _apply(context, () => appearance.selectMode(mode));
                          }
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const FinanceHeading('Paleta de color'),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final textWidth = MediaQuery.textScalerOf(context).scale(14);
              final columns = constraints.maxWidth >= textWidth * 23
                  ? 4
                  : constraints.maxWidth >= textWidth * 11
                  ? 2
                  : 1;
              const gap = AppSpacing.sm;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final palette in MonifyPalette.values)
                    SizedBox(
                      width: width,
                      child: _PaletteOption(
                        palette: palette,
                        selected: palette == appearance.palette,
                        duration: disableAnimations
                            ? Duration.zero
                            : AppAnimations.medium,
                        onTap: () => _apply(
                          context,
                          () => appearance.selectPalette(palette),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          const FinanceHeading('Vista previa', detail: 'Datos de ejemplo'),
          const SizedBox(height: AppSpacing.sm),
          const _ThemePreview(),
        ],
      ),
    );
  }
}

class _PaletteOption extends StatelessWidget {
  const _PaletteOption({
    required this.palette,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final MonifyPalette palette;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Semantics(
      label: 'Paleta ${palette.label}',
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected ? cs.primaryContainer : cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.sm,
              ),
              child: Column(
                spacing: AppSpacing.xs,
                children: [
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: palette.swatches,
                            ),
                          ),
                          child: const SizedBox.square(dimension: 34),
                        ),
                        if (selected)
                          Align(
                            alignment: AlignmentDirectional.bottomEnd,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: cs.onPrimaryContainer,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: cs.primaryContainer,
                                  width: 2,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 12,
                                  color: cs.primaryContainer,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    palette.label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? cs.onPrimaryContainer
                          : cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return FinancePanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: PaletteVisuals.of(context).hero,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.base,
                vertical: AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  Text(
                    'Plata para Hoy',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    Formatos.moneda(45000),
                    style: theme.textTheme.headlineLarge?.copyWith(
                      color: Colors.white,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.base),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.sm,
              children: [
                FinanceMetricGroup(
                  metrics: [
                    FinanceMetric(
                      label: 'Saldo',
                      value: Formatos.moneda(185000),
                    ),
                    FinanceMetric(
                      label: 'Ingresos',
                      value: Formatos.moneda(250000),
                      color: cs.positivo,
                    ),
                    FinanceMetric(
                      label: 'Gastos',
                      value: Formatos.moneda(65000),
                      color: cs.negativo,
                    ),
                  ],
                ),
                _progress(theme, 'Presupuesto semanal', .52, cs.primary),
                _progress(theme, 'Meta de ahorro', .72, cs.ahorro),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _progress(ThemeData theme, String label, double value, Color color) {
    final percent = '${(value * 100).round()} %';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label · $percent', style: theme.textTheme.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        FinanceProgress(label: label, value: value, color: color),
      ],
    );
  }
}
