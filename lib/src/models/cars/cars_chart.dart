import '../../utils/ids.dart';
import '../shared/chart_period.dart';

/// Where Cars shows charts: the overview, a car's Kilometers tab, or a
/// car's Tyres tab.
class CarsScope {
  const CarsScope.overview() : carId = null, tyres = false;

  /// A car's Kilometers tab.
  const CarsScope.car(int this.carId) : tyres = false;

  /// A car's Tyres tab.
  const CarsScope.tyres(int this.carId) : tyres = true;

  /// The scope whose [key] is [key]; null for anything else.
  static CarsScope? fromKey(String key) {
    if (key == 'overview') return const CarsScope.overview();
    final parts = key.split(':');
    final id = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (id == null) return null;
    return switch (parts.first) {
      'car' => CarsScope.car(id),
      'tyres' => CarsScope.tyres(id),
      _ => null,
    };
  }

  /// The car of a car's scope; null on the overview.
  final int? carId;

  /// Whether it's a car's Tyres tab.
  final bool tyres;

  bool get isOverview => carId == null;

  /// The database key of the scope's charts: `overview`, `car:<id>`,
  /// `tyres:<id>`.
  String get key => switch (carId) {
    final id? => tyres ? 'tyres:$id' : 'car:$id',
    null => 'overview',
  };

  /// The kinds of chart its screen can show.
  List<CarsChartKind> get kinds => [
    for (final kind in CarsChartKind.values)
      if (kind.shownOn(this)) kind,
  ];

  @override
  bool operator ==(Object other) =>
      other is CarsScope && other.carId == carId && other.tyres == tyres;

  @override
  int get hashCode => Object.hash(carId, tyres);

  @override
  String toString() => 'CarsScope($key)';
}

/// The kinds of chart Cars shows: the kilometer ones on the overview (every
/// car) and on a car's Kilometers tab, the tyre ones on its Tyres tab.
enum CarsChartKind {
  kmPerMonth('Km per month', 'The km of each month'),
  kmPerYear('Km per year', "Each year's km and a month on average"),
  totalKm('Total km over time', 'The km added up month by month'),
  kmByCar('Km by car', "Each car's share of the km"),
  kmPerTyreSet('Km per tyre set', "Each set's km, current and past"),
  tyreKmOverTime(
    'Tyre km over time',
    "Each set's km, rising while it's on the car",
  ),
  kmPerMonthByTyres(
    'Km per month by tyres',
    "Each month's km, split by the tyres that were on",
  ),
  tyreTimeline('Tyres on the car', 'Which set was on when');

  const CarsChartKind(this.title, this.description);

  final String title;
  final String description;

  /// Whether it has a period (1M … All); the yearly one shows every year,
  /// and the tyre sets' km are all the km they did.
  bool get hasPeriod => this != kmPerYear && this != kmPerTyreSet;

  /// Whether it's a tyre chart (a car's Tyres tab).
  bool get isTyres => switch (this) {
    kmPerTyreSet || tyreKmOverTime || kmPerMonthByTyres || tyreTimeline => true,
    kmPerMonth || kmPerYear || totalKm || kmByCar => false,
  };

  /// Whether [scope]'s screen can show it.
  bool shownOn(CarsScope scope) =>
      scope.tyres ? isTyres : !isTyres && (scope.isOverview || this != kmByCar);
}

/// One chart on a Cars screen.
class CarsChart {
  const CarsChart(
    this.kind, {
    required this.uuid,
    this.period = ChartPeriod.all,
  });

  /// Null for a kind this version doesn't know (from a newer one).
  static CarsChart? fromJson(Map<String, Object?> json) {
    final kind = CarsChartKind.values.asNameMap()[json['kind']];
    if (kind == null) return null;
    final period =
        ChartPeriod.values.asNameMap()[json['period']] ?? ChartPeriod.all;
    return CarsChart(kind, uuid: json['uuid']! as String, period: period);
  }

  /// A screen's charts, in order, from its record in the database's
  /// `carsCharts` store (`{"charts": [chart, …]}`); kinds this version
  /// doesn't know are skipped.
  static List<CarsChart> listFromJson(Map<String, Object?> json) => [
    for (final chart in json['charts']! as List<Object?>)
      ?CarsChart.fromJson(chart! as Map<String, Object?>),
  ];

  /// The record of a screen whose charts are [charts], in order.
  static Map<String, Object?> listToJson(List<CarsChart> charts) => {
    'charts': [for (final chart in charts) chart.toJson()],
  };

  final CarsChartKind kind;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final ChartPeriod period;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'kind': kind.name,
    'period': period.name,
  };

  CarsChart withPeriod(ChartPeriod period) =>
      CarsChart(kind, uuid: uuid, period: period);

  @override
  bool operator ==(Object other) =>
      other is CarsChart &&
      other.kind == kind &&
      other.uuid == uuid &&
      other.period == period;

  @override
  int get hashCode => Object.hash(kind, uuid, period);

  @override
  String toString() => 'CarsChart(${kind.name}, ${period.name})';
}

/// A new chart of [kind], with a uuid of its own. Screens start with none.
CarsChart newCarsChart(CarsChartKind kind) => CarsChart(kind, uuid: newUuid());
