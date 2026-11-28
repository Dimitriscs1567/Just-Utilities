import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting.dart';
import '../../domain/chart_spec.dart';
import '../../state/providers.dart';
import 'date_line_chart.dart';

/// What it was worth (a line) and what had been put in (dashed steps), day
/// by day, in [currency].
class ValueVsInvestedChart extends ConsumerWidget {
  const ValueVsInvestedChart({
    required this.scope,
    required this.period,
    required this.currency,
    super.key,
  });

  final ChartScope scope;
  final ChartPeriod period;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final points = ref.watch(valueSeriesProvider((scope, period))).value;
    if (points == null) return const ChartLoading();
    if (points.isEmpty) {
      return const ChartMessage('Add purchases to see this chart.');
    }
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final last = points.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateLineChart(
          lines: [
            DateLine(
              label: 'Invested',
              points: [for (final p in points) (p.date, p.invested)],
              color: scheme.outline,
              dashed: true,
              steps: true,
            ),
            DateLine(
              label: 'Value',
              points: [for (final p in points) (p.date, p.value)],
              color: scheme.primary,
            ),
          ],
          value: (value, {required axis}) =>
              axis ? formats.axisNumber(value) : formats.money(value, currency),
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [
            (
              scheme.primary,
              'Value ${formats.money(last.value, currency)}',
              false,
            ),
            (
              scheme.outline,
              'Invested ${formats.money(last.invested, currency)}',
              true,
            ),
          ],
        ),
      ],
    );
  }
}

/// The profit as a % of what had been put in, day by day.
class ProfitOverTimeChart extends ConsumerWidget {
  const ProfitOverTimeChart({
    required this.scope,
    required this.period,
    super.key,
  });

  final ChartScope scope;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final points = ref.watch(valueSeriesProvider((scope, period))).value;
    if (points == null) return const ChartLoading();
    final profits = [
      for (final point in points)
        if (point.profitFraction case final profit?) (point.date, profit),
    ];
    if (profits.isEmpty) {
      return const ChartMessage('Add purchases to see this chart.');
    }
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateLineChart(
          lines: [
            DateLine(label: 'Profit', points: profits, color: scheme.primary),
          ],
          horizontalLines: [
            HorizontalLine(y: 0, color: scheme.outline, strokeWidth: 1),
          ],
          value: (value, {required axis}) =>
              axis ? formats.axisPercent(value) : formats.signedPercent(value),
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [
            (
              scheme.primary,
              'Now ${formats.signedPercent(profits.last.$2)}',
              false,
            ),
          ],
        ),
      ],
    );
  }
}

/// A chart's place while its data loads.
class ChartLoading extends StatelessWidget {
  const ChartLoading({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 180,
    child: Center(child: CircularProgressIndicator()),
  );
}
