import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/chart_period.dart';
import '../../../models/stocks/chart_spec.dart';
import '../../../models/stocks/projection_math.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import '../../../providers/stocks/stocks_providers.dart';
import 'allocation_chart.dart';
import 'date_line_chart.dart';
import 'value_charts.dart';

/// The last year's value (a line), then each of the screen's projections
/// as a dashed curve to its date.
class ProjectionsChart extends ConsumerWidget {
  const ProjectionsChart({
    required this.scope,
    required this.currency,
    super.key,
  });

  final ChartScope scope;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projections = ref.watch(projectionsProvider);
    final base = ref.watch(projectionBaseProvider(scope));
    final past = ref.watch(valueSeriesProvider((scope, ChartPeriod.year1)));
    if (!projections.hasValue || !base.hasValue || !past.hasValue) {
      return const ChartLoading();
    }
    final mine = projections.value!
        .where((projection) => projection.stockId == scope.stockId)
        .toList();
    final start = base.value;
    if (mine.isEmpty || start == null) {
      return const ChartMessage('Add a projection to see it here.');
    }
    final today = ref.watch(todayProvider);
    final scheme = Theme.of(context).colorScheme;
    final formats = ref.watch(formatsProvider);
    final curves = [
      for (final projection in mine)
        (projection, projectionCurve(projection, start, today)),
    ];
    final drawn = curves.where((curve) => curve.$2.isNotEmpty).toList();
    if (drawn.isEmpty) {
      return const ChartMessage("These projections can't be worked out yet.");
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateLineChart(
          lines: [
            if (past.value!.isNotEmpty)
              DateLine(
                label: 'Value',
                points: [for (final p in past.value!) (p.date, p.value)],
                color: scheme.primary,
              ),
            for (final (index, (projection, curve)) in drawn.indexed)
              DateLine(
                label: projection.name,
                points: curve,
                color: seriesColor(scheme, index + 1),
                dashed: true,
              ),
          ],
          value: (value, {required axis}) =>
              axis ? formats.axisNumber(value) : formats.money(value, currency),
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [
            for (final (index, (projection, curve)) in drawn.indexed)
              (
                seriesColor(scheme, index + 1),
                '${projection.name} ${formats.money(curve.last.$2, currency)}',
                true,
              ),
          ],
        ),
      ],
    );
  }
}
