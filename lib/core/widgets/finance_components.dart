import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/formatos.dart';

class FinancePanel extends StatelessWidget {
  const FinancePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.base),
    this.color,
    this.radius = AppRadius.xl,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: color ?? colors.cardSurface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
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
                container: true,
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
    this.emphasized = false,
  });

  final String label;
  final String value;
  final Color? color;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style:
                (emphasized
                        ? theme.textTheme.headlineSmall
                        : theme.textTheme.titleMedium)
                    ?.copyWith(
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
        final horizontal =
            constraints.maxWidth >=
            minColumn * metrics.length + AppSpacing.md * (metrics.length - 1);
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
    this.thickness = 6,
  });

  final double value;
  final String label;
  final Color color;
  final Color? background;
  final bool animate;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    final target = value.clamp(0.0, 1.0);
    Widget indicator(double progress) => LinearProgressIndicator(
      value: progress,
      semanticsLabel: label,
      semanticsValue: '${(target * 100).round()} %',
      minHeight: thickness,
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
    this.alignValues = false,
    this.leading,
  });

  final String label;
  final double amount;
  final double total;
  final Color color;
  final bool showShare;
  final bool alignValues;
  final IconData? leading;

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
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: alignValues
                  ? WrapAlignment.spaceBetween
                  : WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [
                if (leading case final icon?)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.xs,
                    children: [
                      Icon(icon, color: color, size: 17),
                      Flexible(child: Text(label, style: theme.bodyMedium)),
                    ],
                  )
                else
                  Text(label, style: theme.bodyMedium),
                Text(
                  detail,
                  style: theme.labelLarge?.copyWith(
                    fontWeight: alignValues ? FontWeight.w700 : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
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
