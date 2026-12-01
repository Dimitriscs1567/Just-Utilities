import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/rent/rent_chart.dart';
import '../../../models/rent/rent_math.dart';
import '../../../providers/rent/rent_actions.dart';
import '../../../providers/rent/rent_providers.dart';
import 'charts_editor.dart';
import 'date_line_chart.dart';
import 'money_per_month_chart.dart';
import 'rent_charts.dart';

/// The kinds of chart a screen can still add: those not on it yet (one of
/// each kind).
List<ChartChoice<RentChartKind>> _choices(List<RentChart> charts) => [
  for (final kind in RentChartKind.values)
    if (!charts.any((chart) => chart.kind == kind))
      ChartChoice(kind: kind, title: kind.title, description: kind.description),
];

/// "Add chart" for [scope]'s screen, which stands where its charts go until
/// it has one.
class AddRentChartButton extends ConsumerWidget {
  const AddRentChartButton({required this.scope, super.key});

  final RentScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) => OutlinedButton.icon(
    onPressed: () async {
      final actions = ref.read(rentActionsProvider);
      final charts = ref.read(rentChartsProvider(scope)).value ?? const [];
      final kind = await pickChart(context, _choices(charts));
      if (kind != null) {
        await actions.saveCharts(scope, [...charts, newRentChart(kind)]);
      }
    },
    icon: const Icon(Icons.add),
    label: const Text('Add chart'),
  );
}

/// [scope]'s charts in the shared [ChartsEditor], their money in
/// [currency]; nothing while it has none (see [AddRentChartButton]).
class RentChartsSection extends ConsumerWidget {
  const RentChartsSection({
    required this.scope,
    required this.currency,
    super.key,
  });

  final RentScope scope;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final charts = ref.watch(rentChartsProvider(scope)).value;
    if (charts == null || charts.isEmpty) return const SizedBox.shrink();
    final series = ref.watch(rentSeriesProvider(scope));
    return ChartsEditor<RentChart, RentChartKind>(
      charts: charts,
      describe: (chart) => EditableChart(
        id: chart.uuid,
        title: chart.kind.title,
        period: chart.kind.hasPeriod ? chart.period : null,
        body: _body(chart, series),
      ),
      choices: _choices(charts),
      create: newRentChart,
      withPeriod: (chart, period) => chart.withPeriod(period),
      onSave: (charts) =>
          ref.read(rentActionsProvider).saveCharts(scope, charts),
    );
  }

  Widget _body(RentChart chart, RentSeries? series) {
    if (series == null) {
      return const ChartMessage(
        "Waiting for today's ECB rate to convert the other currency.",
      );
    }
    final period = chart.period;
    return switch (chart.kind) {
      RentChartKind.rentAndPaid => RentAndPaidChart(
        series: series,
        currency: currency,
        period: period,
      ),
      RentChartKind.paidPerMonth => MoneyPerMonthChart(
        events: series.paid,
        currency: currency,
        period: period,
        empty: 'Add payments to see this chart.',
      ),
      RentChartKind.perYear => RentPerYearChart(
        series: series,
        currency: currency,
      ),
      RentChartKind.rentPerMonth => MoneyPerMonthChart(
        events: series.rent,
        currency: currency,
        period: period,
        empty: rentChartEmpty,
      ),
    };
  }
}
