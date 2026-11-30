import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/chart_period.dart';
import '../../../models/stocks/chart_spec.dart';
import '../../../models/stocks/holdings.dart';
import '../../../providers/stocks/stock_actions.dart';
import '../../../providers/stocks/stocks_providers.dart';
import 'allocation_chart.dart';
import 'charts_editor.dart';
import 'projections_chart.dart';
import 'purchase_charts.dart';
import 'value_charts.dart';
import 'yearly_earnings_chart.dart';

/// The kinds of chart [scope]'s screen can still add: available there and
/// not on it yet (one of each kind).
List<ChartChoice<ChartKind>> _choices(
  ChartScope scope,
  List<ChartSpec> charts,
) => [
  for (final kind in ChartKind.values)
    if (kind.availableFor(scope) && !charts.any((chart) => chart.kind == kind))
      ChartChoice(kind: kind, title: kind.title, description: kind.description),
];

/// Lets the user pick a kind of chart that [scope]'s screen doesn't show
/// yet, and adds it after [charts].
Future<void> addChart(
  BuildContext context,
  WidgetRef ref,
  ChartScope scope,
  List<ChartSpec> charts,
) async {
  final actions = ref.read(stockActionsProvider);
  final picked = await pickChart(context, _choices(scope, charts));
  if (picked == null) return;
  await actions.saveCharts(scope, [...charts, newChart(picked)]);
}

/// A Stocks screen's charts (the overview's, or a stock's), in the shared
/// [ChartsEditor].
class ChartsSection extends ConsumerWidget {
  const ChartsSection({
    required this.scope,
    required this.currency,
    this.holding,
    super.key,
  });

  final ChartScope scope;

  /// € for the overview, the stock's currency on its page.
  final String currency;

  /// The stock of a stock's page.
  final StockHolding? holding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final charts =
        ref.watch(chartSpecsProvider(scope)).value ?? const <ChartSpec>[];
    return ChartsEditor<ChartSpec, ChartKind>(
      charts: charts,
      describe: (chart) => EditableChart(
        id: chart.uuid,
        title: chart.kind.title,
        period: chart.kind.hasPeriod ? chart.period : null,
        body: _body(chart),
      ),
      choices: _choices(scope, charts),
      create: newChart,
      withPeriod: (chart, period) => chart.withPeriod(period),
      onSave: (charts) =>
          ref.read(stockActionsProvider).saveCharts(scope, charts),
    );
  }

  Widget _body(ChartSpec chart) {
    final period = chart.period;
    return switch (chart.kind) {
      ChartKind.valueVsInvested => ValueVsInvestedChart(
        scope: scope,
        period: period,
        currency: currency,
      ),
      ChartKind.profitOverTime => ProfitOverTimeChart(
        scope: scope,
        period: period,
        currency: currency,
      ),
      ChartKind.priceWithBuys => switch (holding) {
        final holding? => PriceWithBuysChart(holding: holding, period: period),
        null => const SizedBox.shrink(),
      },
      ChartKind.profitPerBuy => _ProfitPerBuy(
        scope: scope,
        holding: holding,
        period: period,
      ),
      ChartKind.yearlyEarnings => YearlyEarningsChart(
        scope: scope,
        currency: currency,
      ),
      ChartKind.allocation => const AllocationChart(),
      ChartKind.projections => ProjectionsChart(
        scope: scope,
        currency: currency,
      ),
    };
  }
}

/// Profit per buy of the stock, or of every stock the overall counts.
class _ProfitPerBuy extends ConsumerWidget {
  const _ProfitPerBuy({
    required this.scope,
    required this.holding,
    required this.period,
  });

  final ChartScope scope;
  final StockHolding? holding;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final holding = this.holding;
    if (holding != null) {
      return ProfitPerBuyChart(
        scope: scope,
        holdings: [holding],
        total: holding.profitFraction,
        period: period,
      );
    }
    final portfolio = ref.watch(portfolioProvider).value;
    if (portfolio == null) return const ChartLoading();
    return ProfitPerBuyChart(
      scope: scope,
      holdings: portfolio.counted,
      total: portfolio.profitFraction,
      period: period,
    );
  }
}
