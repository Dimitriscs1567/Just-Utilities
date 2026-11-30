import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/chart_period.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';

/// What a chart's period covers above the chart: "Past year", or "Since
/// Jan 2020" for everything, in grey, then [figures] (each with its color,
/// null for the text's own).
class PeriodLine extends ConsumerWidget {
  const PeriodLine({
    required this.period,
    required this.first,
    required this.figures,
    super.key,
  });

  final ChartPeriod period;

  /// The first month there is, for "Since …".
  final YearMonth first;
  final List<(String text, Color? color)> figures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final span = period == ChartPeriod.all
        ? 'Since ${formats.month(first)}'
        : period.span;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$span  ',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w400,
              ),
            ),
            for (final (index, (text, color)) in figures.indexed) ...[
              if (index > 0) const TextSpan(text: ' · '),
              TextSpan(
                text: text,
                style: TextStyle(color: color),
              ),
            ],
          ],
        ),
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
