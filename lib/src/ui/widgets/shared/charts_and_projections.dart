import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/stocks/chart_spec.dart';
import '../../../models/stocks/holdings.dart';
import '../../../providers/stocks/stocks_providers.dart';
import 'charts_section.dart';
import 'projections_card.dart';

/// A screen's charts and projections (the overview's, or a stock's on its
/// page). A screen starts with neither: until it has a chart, "Add chart"
/// stands where the charts go, and "Add projection" where the projections
/// go (side by side when both are missing).
class ChartsAndProjections extends ConsumerWidget {
  const ChartsAndProjections({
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
    final charts = ref.watch(chartSpecsProvider(scope)).value;
    final projections = ref.watch(projectionsProvider).value;
    // Both come from the database at once; nothing until they have.
    if (charts == null || projections == null) return const SizedBox.shrink();
    final hasProjections = projections.any(
      (projection) => projection.stockId == scope.stockId,
    );

    final addChartButton = OutlinedButton.icon(
      onPressed: () => addChart(context, ref, scope, charts),
      icon: const Icon(Icons.add),
      label: const Text('Add chart'),
    );
    final addProjectionButton = OutlinedButton.icon(
      onPressed: () => context.go('${projectionsPath(scope)}/new'),
      icon: const Icon(Icons.add),
      label: const Text('Add projection'),
    );

    if (charts.isEmpty && !hasProjections) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [addChartButton, addProjectionButton],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (charts.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: addChartButton,
          )
        else
          ChartsSection(scope: scope, currency: currency, holding: holding),
        const SizedBox(height: 16),
        if (hasProjections)
          ProjectionsCard(scope: scope, currency: currency)
        else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: addProjectionButton,
          ),
      ],
    );
  }
}
