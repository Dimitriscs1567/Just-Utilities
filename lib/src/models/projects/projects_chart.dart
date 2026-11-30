import '../../utils/ids.dart';
import '../shared/chart_period.dart';

/// Where Projects shows charts: the overview, a company's Projects tab or
/// a project's page.
class ProjectsScope {
  const ProjectsScope.overview() : companyId = null, projectId = null;

  const ProjectsScope.company(int this.companyId) : projectId = null;

  const ProjectsScope.project(int this.projectId) : companyId = null;

  /// The scope whose [key] is [key]; null for anything else.
  static ProjectsScope? fromKey(String key) {
    if (key == 'overview') return const ProjectsScope.overview();
    final parts = key.split(':');
    final id = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (id == null) return null;
    return switch (parts.first) {
      'company' => ProjectsScope.company(id),
      'project' => ProjectsScope.project(id),
      _ => null,
    };
  }

  /// The company of a company's scope; null otherwise.
  final int? companyId;

  /// The project of a project's scope; null otherwise.
  final int? projectId;

  bool get isOverview => companyId == null && projectId == null;

  /// The database key of the scope's charts: `overview`, `company:<id>`,
  /// `project:<id>`.
  String get key => switch ((companyId, projectId)) {
    (final id?, _) => 'company:$id',
    (_, final id?) => 'project:$id',
    _ => 'overview',
  };

  @override
  bool operator ==(Object other) =>
      other is ProjectsScope &&
      other.companyId == companyId &&
      other.projectId == projectId;

  @override
  int get hashCode => Object.hash(companyId, projectId);

  @override
  String toString() => 'ProjectsScope($key)';
}

/// The kinds of chart Projects shows.
enum ProjectsChartKind {
  earnedAndPaid('Earned and paid', "Over time; the gap is what's owed"),
  hoursPerMonth('Hours per month', 'Hours you logged each month'),
  earnedPerMonth(
    'Earned per month',
    "What each month's hours are worth; a fixed price counts in its start "
        'month',
  ),
  paidPerMonth('Paid per month', 'Payments each month'),
  perYear('Per year', 'Hours, earned and paid each year'),
  hoursByProject('Hours by project', "Each project's share of the hours");

  const ProjectsChartKind(this.title, this.description);

  final String title;
  final String description;

  /// Whether it has a period (1M … All); the yearly one shows every year.
  bool get hasPeriod => this != perYear;

  /// Whether it can be on [scope]'s screen: a project's page has no paid
  /// per month (its share of the payments moves as its company's other
  /// projects change) nor hours by project.
  bool availableFor(ProjectsScope scope) => switch (this) {
    paidPerMonth || hoursByProject => scope.projectId == null,
    _ => true,
  };
}

/// One chart on a Projects screen.
class ProjectsChart {
  const ProjectsChart(
    this.kind, {
    required this.uuid,
    this.period = ChartPeriod.all,
  });

  /// Null for a kind this version doesn't know (from a newer one).
  static ProjectsChart? fromJson(Map<String, Object?> json) {
    final kind = ProjectsChartKind.values.asNameMap()[json['kind']];
    if (kind == null) return null;
    final period =
        ChartPeriod.values.asNameMap()[json['period']] ?? ChartPeriod.all;
    return ProjectsChart(kind, uuid: json['uuid']! as String, period: period);
  }

  /// A screen's charts, in order, from its record in the database's
  /// `projectsCharts` store (`{"charts": [chart, …]}`); kinds this version
  /// doesn't know are skipped.
  static List<ProjectsChart> listFromJson(Map<String, Object?> json) => [
    for (final chart in json['charts']! as List<Object?>)
      ?ProjectsChart.fromJson(chart! as Map<String, Object?>),
  ];

  /// The record of a screen whose charts are [charts], in order.
  static Map<String, Object?> listToJson(List<ProjectsChart> charts) => {
    'charts': [for (final chart in charts) chart.toJson()],
  };

  final ProjectsChartKind kind;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final ChartPeriod period;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'kind': kind.name,
    'period': period.name,
  };

  ProjectsChart withPeriod(ChartPeriod period) =>
      ProjectsChart(kind, uuid: uuid, period: period);

  @override
  bool operator ==(Object other) =>
      other is ProjectsChart &&
      other.kind == kind &&
      other.uuid == uuid &&
      other.period == period;

  @override
  int get hashCode => Object.hash(kind, uuid, period);

  @override
  String toString() => 'ProjectsChart(${kind.name}, ${period.name})';
}

/// A new chart of [kind], with a uuid of its own. Screens start with none.
ProjectsChart newProjectsChart(ProjectsChartKind kind) =>
    ProjectsChart(kind, uuid: newUuid());
