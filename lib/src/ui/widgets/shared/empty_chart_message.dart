import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/stocks/chart_spec.dart';
import '../../../providers/stocks/stocks_providers.dart';
import 'date_line_chart.dart';

/// What a chart with nothing to draw says on [scope]'s screen: to add
/// purchases when it has none, or that the prices haven't come yet (before
/// the first refresh, or offline after an import).
class EmptyChartMessage extends ConsumerWidget {
  const EmptyChartMessage({required this.scope, super.key});

  final ChartScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final holdings = ref.watch(holdingsProvider).value ?? const [];
    final hasPurchases = holdings.any(
      (holding) =>
          (scope.isOverview || holding.stock.id == scope.stockId) &&
          holding.purchases.isNotEmpty,
    );
    return ChartMessage(
      hasPurchases ? 'No prices yet.' : 'Add purchases to see this chart.',
    );
  }
}
