import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/chart_period.dart';
import '../../../models/stocks/chart_spec.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/stocks/stocks_providers.dart';
import '../../theme/app_theme.dart';
import 'date_line_chart.dart';
import 'empty_chart_message.dart';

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
    if (points.isEmpty) return EmptyChartMessage(scope: scope);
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

/// The profit as a % of what had been put in, day by day; above it, what
/// the period earned and its % of the money invested on average in it, as
/// in the yearly earnings ("This year +€679.94 · +13.19%").
class ProfitOverTimeChart extends ConsumerWidget {
  const ProfitOverTimeChart({
    required this.scope,
    required this.period,
    required this.currency,
    super.key,
  });

  final ChartScope scope;
  final ChartPeriod period;

  /// € for the overview, the stock's currency on its page.
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final points = ref.watch(valueSeriesProvider((scope, period))).value;
    if (points == null) return const ChartLoading();
    final profits = [
      for (final point in points)
        if (point.profitFraction case final profit?) (point.date, profit),
    ];
    if (profits.isEmpty) return EmptyChartMessage(scope: scope);
    final formats = ref.watch(formatsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final finance = FinanceColors.of(context);
    final earnings = ref.watch(periodEarningsProvider((scope, period))).value;
    // Over the whole time it's the total's profit %, as "Now" below and the
    // cards say, so the same amount doesn't get a second percentage.
    final fraction = period == ChartPeriod.all
        ? profits.last.$2
        : earnings?.earnedFraction;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (earnings != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${period.span}  ',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  TextSpan(
                    text: formats.signedMoney(earnings.earned, currency),
                    style: TextStyle(color: finance.forValue(earnings.earned)),
                  ),
                  if (fraction != null) ...[
                    TextSpan(
                      text: ' · ',
                      style: TextStyle(
                        color: finance.forValue(earnings.earned),
                      ),
                    ),
                    TextSpan(
                      text: formats.signedPercent(fraction),
                      style: TextStyle(color: finance.forValue(fraction)),
                    ),
                  ],
                ],
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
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
