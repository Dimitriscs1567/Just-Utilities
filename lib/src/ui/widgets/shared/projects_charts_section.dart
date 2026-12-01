import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/projects_chart.dart';
import '../../../models/projects/projects_math.dart';
import '../../../providers/projects/project_actions.dart';
import '../../../providers/projects/projects_providers.dart';
import 'charts_editor.dart';
import 'date_line_chart.dart';
import 'money_per_month_chart.dart';
import 'projects_charts.dart';

/// The kinds of chart [scope]'s screen can still add: those it can show,
/// and not on it yet (one of each kind).
List<ChartChoice<ProjectsChartKind>> _choices(
  ProjectsScope scope,
  List<ProjectsChart> charts,
) => [
  for (final kind in ProjectsChartKind.values)
    if (kind.availableFor(scope) && !charts.any((chart) => chart.kind == kind))
      ChartChoice(kind: kind, title: kind.title, description: kind.description),
];

/// "Add chart" for [scope]'s screen, which stands where its charts go until
/// it has one.
class AddProjectsChartButton extends ConsumerWidget {
  const AddProjectsChartButton({required this.scope, super.key});

  final ProjectsScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) => OutlinedButton.icon(
    onPressed: () async {
      final actions = ref.read(projectActionsProvider);
      final charts = ref.read(projectsChartsProvider(scope)).value ?? const [];
      final kind = await pickChart(context, _choices(scope, charts));
      if (kind != null) {
        await actions.saveCharts(scope, [...charts, newProjectsChart(kind)]);
      }
    },
    icon: const Icon(Icons.add),
    label: const Text('Add chart'),
  );
}

/// [scope]'s charts in the shared [ChartsEditor], their money in
/// [currency]; nothing while it has none (see [AddProjectsChartButton]).
class ProjectsChartsSection extends ConsumerWidget {
  const ProjectsChartsSection({
    required this.scope,
    required this.currency,
    super.key,
  });

  final ProjectsScope scope;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final charts = ref.watch(projectsChartsProvider(scope)).value;
    if (charts == null || charts.isEmpty) return const SizedBox.shrink();
    final series = ref.watch(projectsSeriesProvider(scope));
    return ChartsEditor<ProjectsChart, ProjectsChartKind>(
      charts: charts,
      describe: (chart) => EditableChart(
        id: chart.uuid,
        title: chart.kind.title,
        period: chart.kind.hasPeriod ? chart.period : null,
        body: _body(chart, series),
      ),
      choices: _choices(scope, charts),
      create: newProjectsChart,
      withPeriod: (chart, period) => chart.withPeriod(period),
      onSave: (charts) =>
          ref.read(projectActionsProvider).saveCharts(scope, charts),
    );
  }

  Widget _body(ProjectsChart chart, ProjectsSeries? series) {
    if (series == null) {
      return const ChartMessage(
        "Waiting for today's ECB rate to convert the other currency.",
      );
    }
    final period = chart.period;
    return switch (chart.kind) {
      ProjectsChartKind.earnedAndPaid => EarnedAndPaidChart(
        series: series,
        currency: currency,
        period: period,
      ),
      ProjectsChartKind.hoursPerMonth => HoursPerMonthChart(
        series: series,
        period: period,
      ),
      ProjectsChartKind.earnedPerMonth => MoneyPerMonthChart(
        events: series.earned,
        currency: currency,
        period: period,
        empty: 'Log hours to see this chart.',
      ),
      ProjectsChartKind.paidPerMonth => MoneyPerMonthChart(
        events: series.paid,
        currency: currency,
        period: period,
        empty: 'Add payments to see this chart.',
      ),
      ProjectsChartKind.perYear => ProjectsPerYearChart(
        series: series,
        currency: currency,
      ),
      ProjectsChartKind.hoursByProject => HoursByProjectChart(
        series: series,
        period: period,
      ),
    };
  }
}
