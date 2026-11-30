import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/stocks/chart_series.dart';
import '../../../models/stocks/chart_spec.dart';
import '../../../providers/shared/exchange_rates_providers.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/stocks/stocks_providers.dart';
import 'empty_chart_message.dart';
import 'value_charts.dart';

/// Colors for chart series after the palette's own two (indigo, amber).
const seriesColors = [
  Color(0xFF0D9488),
  Color(0xFFDB2777),
  Color(0xFF0284C7),
  Color(0xFF65A30D),
  Color(0xFFEA580C),
  Color(0xFF7C3AED),
];

/// The color of series [index]: indigo, amber, then [seriesColors].
Color seriesColor(ColorScheme scheme, int index) => switch (index) {
  0 => scheme.primary,
  1 => scheme.tertiary,
  _ => seriesColors[(index - 2) % seriesColors.length],
};

/// Each stock's share of the overall: a ring and a list.
class AllocationChart extends ConsumerWidget {
  const AllocationChart({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final portfolio = ref.watch(portfolioProvider);
    final rates = ref.watch(fxRatesProvider);
    if (!portfolio.hasValue || !rates.hasValue) return const ChartLoading();
    final shares = allocation(portfolio.value!, rates.value);
    if (shares.isEmpty) {
      return const EmptyChartMessage(scope: ChartScope.overview());
    }
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final total = portfolio.value!.value;
    return Row(
      children: [
        SizedBox(
          width: 120,
          height: 120,
          child: PieChart(
            PieChartData(
              startDegreeOffset: -90,
              centerSpaceRadius: 34,
              sectionsSpace: shares.length > 1 ? 2 : 0,
              pieTouchData: PieTouchData(enabled: false),
              sections: [
                for (final (index, (_, share)) in shares.indexed)
                  PieChartSectionData(
                    value: share,
                    color: seriesColor(theme.colorScheme, index),
                    radius: 18,
                    showTitle: false,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, (holding, share)) in shares.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 5,
                        backgroundColor: seriesColor(theme.colorScheme, index),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(holding.stock.ticker)),
                      Text(
                        '${formats.percent(share)} · '
                        '${formats.money(share * total, 'EUR')}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
