import '../../utils/ids.dart';
import '../shared/chart_period.dart';

/// Where Rent shows charts: the overview, or a rent's Months tab.
class RentScope {
  const RentScope.overview() : rentId = null;

  const RentScope.rent(int this.rentId);

  /// The scope whose [key] is [key]; null for anything else.
  static RentScope? fromKey(String key) {
    if (key == 'overview') return const RentScope.overview();
    final parts = key.split(':');
    final id = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (parts.first != 'rent' || id == null) return null;
    return RentScope.rent(id);
  }

  /// The rent of a rent's scope; null on the overview.
  final int? rentId;

  bool get isOverview => rentId == null;

  /// The database key of the scope's charts: `overview`, `rent:<id>`.
  String get key => switch (rentId) {
    final id? => 'rent:$id',
    null => 'overview',
  };

  @override
  bool operator ==(Object other) =>
      other is RentScope && other.rentId == rentId;

  @override
  int get hashCode => rentId.hashCode;

  @override
  String toString() => 'RentScope($key)';
}

/// The kinds of chart Rent shows, each on the overview and on a rent's
/// page.
enum RentChartKind {
  rentAndPaid('Rent and paid', 'Running totals of the rent and the payments'),
  paidPerMonth('Paid per month', 'What was paid each month'),
  perYear('Per year', "Each year's rent and payments"),
  rentPerMonth('Rent per month', "Each month's rent");

  const RentChartKind(this.title, this.description);

  final String title;
  final String description;

  /// Whether it has a period (1M … All); the yearly one shows every year.
  bool get hasPeriod => this != perYear;
}

/// One chart on a Rent screen.
class RentChart {
  const RentChart(
    this.kind, {
    required this.uuid,
    this.period = ChartPeriod.all,
  });

  /// Null for a kind this version doesn't know (from a newer one).
  static RentChart? fromJson(Map<String, Object?> json) {
    final kind = RentChartKind.values.asNameMap()[json['kind']];
    if (kind == null) return null;
    final period =
        ChartPeriod.values.asNameMap()[json['period']] ?? ChartPeriod.all;
    return RentChart(kind, uuid: json['uuid']! as String, period: period);
  }

  /// A screen's charts, in order, from its record in the database's
  /// `rentCharts` store (`{"charts": [chart, …]}`); kinds this version
  /// doesn't know are skipped.
  static List<RentChart> listFromJson(Map<String, Object?> json) => [
    for (final chart in json['charts']! as List<Object?>)
      ?RentChart.fromJson(chart! as Map<String, Object?>),
  ];

  /// The record of a screen whose charts are [charts], in order.
  static Map<String, Object?> listToJson(List<RentChart> charts) => {
    'charts': [for (final chart in charts) chart.toJson()],
  };

  final RentChartKind kind;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final ChartPeriod period;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'kind': kind.name,
    'period': period.name,
  };

  RentChart withPeriod(ChartPeriod period) =>
      RentChart(kind, uuid: uuid, period: period);

  @override
  bool operator ==(Object other) =>
      other is RentChart &&
      other.kind == kind &&
      other.uuid == uuid &&
      other.period == period;

  @override
  int get hashCode => Object.hash(kind, uuid, period);

  @override
  String toString() => 'RentChart(${kind.name}, ${period.name})';
}

/// A new chart of [kind], with a uuid of its own. Screens start with none.
RentChart newRentChart(RentChartKind kind) => RentChart(kind, uuid: newUuid());
