import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/chart_period.dart';
import '../../../models/stocks/chart_series.dart';
import '../../../models/stocks/chart_spec.dart';
import '../../../models/stocks/holdings.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import '../../../providers/stocks/stocks_providers.dart';
import 'date_line_chart.dart';
import 'empty_chart_message.dart';
import 'value_charts.dart';

/// A stock's daily close (a line) and its purchases (dots at what was paid
/// per share, split-adjusted).
class PriceWithBuysChart extends ConsumerWidget {
  const PriceWithBuysChart({
    required this.holding,
    required this.period,
    super.key,
  });

  final StockHolding holding;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(priceHistoryProvider(holding.stock.symbol));
    if (!history.hasValue) return const ChartLoading();
    final today = ref.watch(todayProvider);
    final data = priceWithBuys(
      holding: holding,
      history: history.value,
      today: today,
      from: period.start(today),
    );
    if (data.closes.isEmpty) {
      return const ChartMessage('No prices for this period yet.');
    }
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final currency = holding.stock.currency;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateLineChart(
          lines: [
            DateLine(
              label: 'Close',
              points: data.closes,
              color: scheme.primary,
            ),
            if (data.buys.isNotEmpty)
              DateLine(
                label: 'Bought at',
                points: data.buys,
                color: scheme.tertiary,
                dotsOnly: true,
              ),
          ],
          value: (value, {required axis}) =>
              axis ? formats.axisNumber(value) : formats.money(value, currency),
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [
            (scheme.primary, 'Daily close', false),
            (scheme.tertiary, 'Your buys', false),
          ],
        ),
      ],
    );
  }
}

/// Each purchase's profit % at today's price (a line through the
/// purchases) and the total profit % (dashed), like the sheet's chart.
class ProfitPerBuyChart extends ConsumerWidget {
  const ProfitPerBuyChart({
    required this.scope,
    required this.holdings,
    required this.total,
    required this.period,
    super.key,
  });

  final ChartScope scope;

  /// The stock, or every stock the overall counts.
  final List<StockHolding> holdings;

  /// The total profit fraction; null without a price.
  final double? total;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final points = profitPerBuy(holdings: holdings, from: period.start(today));
    if (points.isEmpty) {
      final from = period.start(today);
      final anyInPeriod = holdings.any(
        (holding) => holding.purchases.any(
          (result) => from == null || !result.purchase.date.isBefore(from),
        ),
      );
      return anyInPeriod || holdings.every((h) => h.purchases.isEmpty)
          ? EmptyChartMessage(scope: scope)
          : const ChartMessage('No purchases in this period.');
    }
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final total = this.total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateLineChart(
          lines: [
            DateLine(
              label: 'Profit',
              points: points,
              color: scheme.primary,
              dots: true,
            ),
          ],
          horizontalLines: [
            HorizontalLine(y: 0, color: scheme.outline, strokeWidth: 1),
            if (total != null)
              HorizontalLine(
                y: total,
                color: scheme.tertiary,
                strokeWidth: 1.5,
                dashArray: const [4, 3],
              ),
          ],
          value: (value, {required axis}) =>
              axis ? formats.axisPercent(value) : formats.signedPercent(value),
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [
            (scheme.primary, "Each buy's profit %", false),
            if (total != null)
              (scheme.tertiary, 'Total ${formats.signedPercent(total)}', true),
          ],
        ),
      ],
    );
  }
}
