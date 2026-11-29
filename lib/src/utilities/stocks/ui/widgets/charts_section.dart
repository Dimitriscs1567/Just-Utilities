import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/chart_spec.dart';
import '../../domain/holdings.dart';
import '../../state/providers.dart';
import '../../state/stock_actions.dart';
import '../charts/allocation_chart.dart';
import '../charts/projections_chart.dart';
import '../charts/purchase_charts.dart';
import '../charts/value_charts.dart';
import '../charts/yearly_earnings_chart.dart';

/// Lets the user pick a kind of chart that [scope]'s screen doesn't show
/// yet, and adds it after [charts].
Future<void> addChart(
  BuildContext context,
  WidgetRef ref,
  ChartScope scope,
  List<ChartSpec> charts,
) async {
  final actions = ref.read(stockActionsProvider);
  final present = {for (final chart in charts) chart.kind};
  final kinds = [
    for (final kind in ChartKind.values)
      if (kind.availableFor(scope) && !present.contains(kind)) kind,
  ];
  final picked = await showModalBottomSheet<ChartKind>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'Add a chart',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final kind in kinds)
            ListTile(
              title: Text(kind.title),
              subtitle: Text(kind.description),
              onTap: () => Navigator.pop(context, kind),
            ),
        ],
      ),
    ),
  );
  if (picked == null) return;
  await actions.saveCharts(scope, [...charts, newChart(picked)]);
}

/// A screen's charts under a "Charts" heading. Edit turns them into a list
/// to drag, remove from and add to, until Done.
class ChartsSection extends ConsumerStatefulWidget {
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
  ConsumerState<ChartsSection> createState() => _ChartsSectionState();
}

class _ChartsSectionState extends ConsumerState<ChartsSection> {
  bool _editing = false;

  ChartScope get _scope => widget.scope;

  void _save(List<ChartSpec> charts) =>
      ref.read(stockActionsProvider).saveCharts(_scope, charts);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final charts =
        ref.watch(chartSpecsProvider(_scope)).value ?? const <ChartSpec>[];
    final canAdd = ChartKind.values.any(
      (kind) => kind.availableFor(_scope) && !charts.any((c) => c.kind == kind),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Charts', style: theme.textTheme.titleMedium)),
            TextButton(
              onPressed: () => setState(() => _editing = !_editing),
              child: Text(_editing ? 'Done' : 'Edit'),
            ),
          ],
        ),
        if (_editing) ...[
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            // [to] is already the index after removing the moved chart.
            onReorderItem: (from, to) {
              final reordered = [...charts];
              final moved = reordered.removeAt(from);
              reordered.insert(to, moved);
              _save(reordered);
            },
            children: [
              for (final (index, chart) in charts.indexed)
                Padding(
                  key: ValueKey(chart.uuid),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_indicator),
                      ),
                      title: Text(
                        chart.kind.hasPeriod
                            ? '${chart.kind.title} · ${chart.period.label}'
                            : chart.kind.title,
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove ${chart.kind.title}',
                        icon: Icon(Icons.close, color: theme.colorScheme.error),
                        onPressed: () => _save([...charts]..removeAt(index)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (canAdd)
            OutlinedButton.icon(
              onPressed: () => addChart(context, ref, _scope, charts),
              icon: const Icon(Icons.add),
              label: const Text('Add chart'),
            ),
        ] else
          for (final (index, chart) in charts.indexed) ...[
            if (index > 0) const SizedBox(height: 12),
            _ChartCard(
              chart: chart,
              body: _body(chart),
              onPeriod: (period) {
                final changed = [...charts];
                changed[index] = chart.withPeriod(period);
                _save(changed);
              },
            ),
          ],
      ],
    );
  }

  Widget _body(ChartSpec chart) {
    final period = chart.period;
    return switch (chart.kind) {
      ChartKind.valueVsInvested => ValueVsInvestedChart(
        scope: _scope,
        period: period,
        currency: widget.currency,
      ),
      ChartKind.profitOverTime => ProfitOverTimeChart(
        scope: _scope,
        period: period,
        currency: widget.currency,
      ),
      ChartKind.priceWithBuys => switch (widget.holding) {
        final holding? => PriceWithBuysChart(holding: holding, period: period),
        null => const SizedBox.shrink(),
      },
      ChartKind.profitPerBuy => _ProfitPerBuy(
        scope: _scope,
        holding: widget.holding,
        period: period,
      ),
      ChartKind.yearlyEarnings => YearlyEarningsChart(
        scope: _scope,
        currency: widget.currency,
      ),
      ChartKind.allocation => const AllocationChart(),
      ChartKind.projections => ProjectionsChart(
        scope: _scope,
        currency: widget.currency,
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

/// A chart in a card: its title, its period (when it has one) and the
/// chart.
class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.chart,
    required this.body,
    required this.onPeriod,
  });

  final ChartSpec chart;
  final Widget body;
  final ValueChanged<ChartPeriod> onPeriod;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    chart.kind.title,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (chart.kind.hasPeriod)
                  PopupMenuButton<ChartPeriod>(
                    tooltip: 'Period of ${chart.kind.title}',
                    initialValue: chart.period,
                    onSelected: onPeriod,
                    itemBuilder: (context) => [
                      for (final period in ChartPeriod.values)
                        PopupMenuItem(value: period, child: Text(period.label)),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            chart.period.label,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Icon(
                            Icons.arrow_drop_down,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 40),
              ],
            ),
            const SizedBox(height: 4),
            body,
          ],
        ),
      ),
    );
  }
}
