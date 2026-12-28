import '../../utils/ids.dart';
import '../shared/chart_period.dart';

/// Finances' two tabs; each has its own charts.
enum FinancesTab {
  savings('Savings'),
  salary('Salary');

  const FinancesTab(this.title);

  final String title;

  /// The database key of its charts (`savings`).
  String get key => name;
}

/// The kinds of chart Finances shows, each on one tab.
enum FinanceChartKind {
  balanceOverTime(
    FinancesTab.savings,
    'Balance over time',
    'Your balance at the end of each month',
  ),
  savingsPerMonth(
    FinancesTab.savings,
    'Savings per month',
    'What each month saved, one-offs left out',
  ),
  savingsPerYear(
    FinancesTab.savings,
    'Savings per year',
    "Each year's savings, a month on average and the share of net pay",
  ),
  shareOfNetPay(
    FinancesTab.savings,
    'Share of net pay saved',
    "Each month's savings as a % of the previous month's net pay",
  ),
  salaryOverTime(
    FinancesTab.salary,
    'Salary over time',
    'Net and gross, month by month',
  ),
  taxOverTime(
    FinancesTab.salary,
    'Tax % over time',
    "Each month's tax as a % of gross",
  ),
  salaryPerYear(
    FinancesTab.salary,
    'Salary per year',
    "Each year's net, gross and tax %",
  );

  const FinanceChartKind(this.tab, this.title, this.description);

  /// The tab it's on.
  final FinancesTab tab;
  final String title;
  final String description;

  /// Whether it has a period (1M … All); the yearly ones show every year.
  bool get hasPeriod => this != savingsPerYear && this != salaryPerYear;
}

/// One chart on a Finances tab.
class FinanceChart {
  const FinanceChart(
    this.kind, {
    required this.uuid,
    this.period = ChartPeriod.all,
  });

  /// Null for a kind this version doesn't know (from a newer one).
  static FinanceChart? fromJson(Map<String, Object?> json) {
    final kind = FinanceChartKind.values.asNameMap()[json['kind']];
    if (kind == null) return null;
    final period =
        ChartPeriod.values.asNameMap()[json['period']] ?? ChartPeriod.all;
    return FinanceChart(kind, uuid: json['uuid']! as String, period: period);
  }

  /// A tab's charts, in order, from its record in the database's
  /// `financesCharts` store (`{"charts": [chart, …]}`); kinds this version
  /// doesn't know are skipped.
  static List<FinanceChart> listFromJson(Map<String, Object?> json) => [
    for (final chart in json['charts']! as List<Object?>)
      ?FinanceChart.fromJson(chart! as Map<String, Object?>),
  ];

  /// The record of a tab whose charts are [charts], in order.
  static Map<String, Object?> listToJson(List<FinanceChart> charts) => {
    'charts': [for (final chart in charts) chart.toJson()],
  };

  final FinanceChartKind kind;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final ChartPeriod period;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'kind': kind.name,
    'period': period.name,
  };

  FinanceChart withPeriod(ChartPeriod period) =>
      FinanceChart(kind, uuid: uuid, period: period);

  @override
  bool operator ==(Object other) =>
      other is FinanceChart &&
      other.kind == kind &&
      other.uuid == uuid &&
      other.period == period;

  @override
  int get hashCode => Object.hash(kind, uuid, period);

  @override
  String toString() => 'FinanceChart(${kind.name}, ${period.name})';
}

/// A new chart of [kind], with a uuid of its own. Tabs start with none.
FinanceChart newFinanceChart(FinanceChartKind kind) =>
    FinanceChart(kind, uuid: newUuid());
