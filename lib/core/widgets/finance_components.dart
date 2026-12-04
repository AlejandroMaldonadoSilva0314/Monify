import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/formatos.dart';

class FinancePanel extends StatelessWidget {
  const FinancePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.base),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.cardSurface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .45)),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class FinanceHeading extends StatelessWidget {
  const FinanceHeading(this.title, {super.key, this.detail, this.action});

  final String title;
  final String? detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: theme.textTheme.titleLarge),
              ),
              if (detail != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  detail!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        ?action,
      ],
    );
  }
}

class FinanceMetric extends StatelessWidget {
  const FinanceMetric({
    super.key,
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class FinanceMetricGroup extends StatelessWidget {
  const FinanceMetricGroup({super.key, required this.metrics});

  final List<FinanceMetric> metrics;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minColumn = MediaQuery.textScalerOf(context).scale(105);
        final horizontal = constraints.maxWidth >= minColumn * metrics.length;
        return Flex(
          direction: horizontal ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.md,
          children: [
            for (final metric in metrics)
              if (horizontal) Expanded(child: metric) else metric,
          ],
        );
      },
    );
  }
}

class FinanceEmptyState extends StatelessWidget {
  const FinanceEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });

  final IconData icon;
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return FinancePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Icon(icon, color: cs.onPrimaryContainer),
            ),
          ),
          const SizedBox(height: AppSpacing.base),
          FinanceHeading(title, detail: description),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.base),
            action!,
          ],
        ],
      ),
    );
  }
}

class FinanceProgress extends StatelessWidget {
  const FinanceProgress({
    super.key,
    required this.value,
    required this.label,
    required this.color,
    this.background,
    this.animate = false,
  });

  final double value;
  final String label;
  final Color color;
  final Color? background;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final target = value.clamp(0.0, 1.0);
    Widget indicator(double progress) => LinearProgressIndicator(
      value: progress,
      semanticsLabel: label,
      semanticsValue: '${(target * 100).round()} %',
      minHeight: 6,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      color: color,
      backgroundColor:
          background ?? Theme.of(context).colorScheme.surfaceContainerHighest,
    );
    if (!animate || MediaQuery.disableAnimationsOf(context)) {
      return indicator(target);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: AppAnimations.medium,
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) => indicator(progress),
    );
  }
}

class FinanceChartBar extends StatelessWidget {
  const FinanceChartBar({
    super.key,
    required this.label,
    required this.amount,
    required this.total,
    required this.color,
    this.showShare = false,
  });

  final String label;
  final double amount;
  final double total;
  final Color color;
  final bool showShare;

  @override
  Widget build(BuildContext context) {
    final ratio = total > 0 ? (amount / total).clamp(0.0, 1.0) : 0.0;
    final formatted = Formatos.moneda(amount);
    final share = '${(ratio * 100).round()} %';
    final detail = showShare ? '$formatted · $share' : formatted;
    final theme = Theme.of(context).textTheme;
    return Semantics(
      label: '$label, $detail',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              Text(label, style: theme.bodyMedium),
              Text(detail, style: theme.labelLarge),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          FinanceProgress(
            value: ratio,
            label: label,
            color: color,
            animate: true,
          ),
        ],
      ),
    );
  }
}
