import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/cars/cars_chart.dart';
import '../../../models/cars/cars_math.dart';
import '../../../providers/cars/car_actions.dart';
import '../../../providers/cars/cars_providers.dart';
import 'cars_charts.dart';
import 'charts_editor.dart';
import 'tyre_charts.dart';

/// The kinds of chart [scope]'s screen can still add: its kinds not on it
/// yet (one of each kind).
List<ChartChoice<CarsChartKind>> _choices(
  CarsScope scope,
  List<CarsChart> charts,
) => [
  for (final kind in scope.kinds)
    if (!charts.any((chart) => chart.kind == kind))
      ChartChoice(kind: kind, title: kind.title, description: kind.description),
];

/// "Add chart" for [scope]'s screen, which stands where its charts go until
/// it has one.
class AddCarsChartButton extends ConsumerWidget {
  const AddCarsChartButton({required this.scope, super.key});

  final CarsScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) => OutlinedButton.icon(
    onPressed: () async {
      final actions = ref.read(carActionsProvider);
      final charts = ref.read(carsChartsProvider(scope)).value ?? const [];
      final kind = await pickChart(context, _choices(scope, charts));
      if (kind != null) {
        await actions.saveCharts(scope, [...charts, newCarsChart(kind)]);
      }
    },
    icon: const Icon(Icons.add),
    label: const Text('Add chart'),
  );
}

/// [scope]'s charts in the shared [ChartsEditor]; nothing while it has none
/// (see [AddCarsChartButton]).
class CarsChartsSection extends ConsumerWidget {
  const CarsChartsSection({required this.scope, super.key});

  final CarsScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final charts = ref.watch(carsChartsProvider(scope)).value;
    final figures = ref.watch(carsFiguresProvider);
    if (charts == null || charts.isEmpty || figures == null) {
      return const SizedBox.shrink();
    }
    final carId = scope.carId;
    final work = carId == null ? null : figures.workOf(carId);
    if (carId != null && work == null) return const SizedBox.shrink();
    return ChartsEditor<CarsChart, CarsChartKind>(
      charts: charts,
      describe: (chart) => EditableChart(
        id: chart.uuid,
        title: chart.kind.title,
        period: chart.kind.hasPeriod ? chart.period : null,
        body: _body(chart, figures, work),
      ),
      choices: _choices(scope, charts),
      create: newCarsChart,
      withPeriod: (chart, period) => chart.withPeriod(period),
      onSave: (charts) =>
          ref.read(carActionsProvider).saveCharts(scope, charts),
    );
  }

  /// [chart] of [work]'s car, or of every car on the overview.
  Widget _body(CarsChart chart, CarsFigures figures, CarWork? work) {
    final events = work?.summary.events ?? figures.totals.km.events;
    final period = chart.period;
    return switch (chart.kind) {
      CarsChartKind.kmPerMonth => KmPerMonthChart(
        events: events,
        period: period,
      ),
      CarsChartKind.kmPerYear => KmPerYearChart(events: events),
      CarsChartKind.totalKm => TotalKmChart(events: events, period: period),
      CarsChartKind.kmByCar => KmByCarChart(work: figures.work, period: period),
      CarsChartKind.kmPerTyreSet => KmPerTyreSetChart(work: work!),
      CarsChartKind.tyreKmOverTime => TyreKmChart(work: work!, period: period),
      CarsChartKind.kmPerMonthByTyres => KmByTyresChart(
        work: work!,
        period: period,
      ),
      CarsChartKind.tyreTimeline => TyreTimelineChart(
        work: work!,
        period: period,
      ),
    };
  }
}
