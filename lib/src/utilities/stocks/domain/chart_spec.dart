import '../../../core/ids.dart';
import '../../../core/local_date.dart';

/// Where charts and projections are shown: the overview or one stock.
class ChartScope {
  const ChartScope.overview() : stockId = null;

  const ChartScope.stock(int this.stockId);

  /// The scope whose [key] is [key]; null for anything else.
  static ChartScope? fromKey(String key) {
    if (key == 'overview') return const ChartScope.overview();
    if (!key.startsWith('stock:')) return null;
    final id = int.tryParse(key.substring('stock:'.length));
    return id == null ? null : ChartScope.stock(id);
  }

  /// Null for the overview.
  final int? stockId;

  bool get isOverview => stockId == null;

  /// The database key of the scope's charts.
  String get key => stockId == null ? 'overview' : 'stock:$stockId';

  @override
  bool operator ==(Object other) =>
      other is ChartScope && other.stockId == stockId;

  @override
  int get hashCode => stockId.hashCode;

  @override
  String toString() => 'ChartScope($key)';
}

/// The kinds of chart a screen can show.
enum ChartKind {
  valueVsInvested(
    'Value vs invested',
    'What it was worth and what you had put in, day by day',
  ),
  profitOverTime(
    'Profit % over time',
    "Your profit as a % of what you'd put in, day by day",
  ),
  priceWithBuys('Price with your buys', 'The daily close and your purchases'),
  profitPerBuy(
    'Profit per buy',
    "Each purchase's profit % and the total, like your sheet",
  ),
  yearlyEarnings('Yearly earnings', 'What you earned in each calendar year'),
  allocation('Allocation', "Each stock's share of the overall"),
  projections('Projections', 'Your projections as curves to their dates');

  const ChartKind(this.title, this.description);

  final String title;
  final String description;

  /// Whether it has a period (1M … All).
  bool get hasPeriod => switch (this) {
    valueVsInvested || profitOverTime || priceWithBuys || profitPerBuy => true,
    _ => false,
  };

  /// Whether it can be on [scope]'s screen: price with buys is a stock's,
  /// allocation the overview's.
  bool availableFor(ChartScope scope) => switch (this) {
    priceWithBuys => !scope.isOverview,
    allocation => scope.isOverview,
    _ => true,
  };
}

/// How far back a chart reaches.
enum ChartPeriod {
  month1('1M', 'Past month'),
  month3('3M', 'Past 3 months'),
  month6('6M', 'Past 6 months'),
  ytd('YTD', 'This year'),
  year1('1Y', 'Past year'),
  all('All', 'Since your first buy');

  const ChartPeriod(this.label, this.span);

  /// Its name in the chart's period menu: 6M.
  final String label;

  /// The days it covers, in words: "Past 6 months".
  final String span;

  /// The first day it shows; null for everything.
  LocalDate? start(LocalDate today) {
    DateTime monthsBack(int months) =>
        DateTime.utc(today.year, today.month - months, today.day);
    final start = switch (this) {
      month1 => monthsBack(1),
      month3 => monthsBack(3),
      month6 => monthsBack(6),
      ytd => DateTime.utc(today.year),
      year1 => DateTime.utc(today.year - 1, today.month, today.day),
      all => null,
    };
    return start == null ? null : LocalDate.fromDateTime(start);
  }
}

/// One chart on a screen.
class ChartSpec {
  const ChartSpec(
    this.kind, {
    required this.uuid,
    this.period = ChartPeriod.all,
  });

  /// Null for a kind this version doesn't know (from a newer one).
  static ChartSpec? fromJson(Map<String, Object?> json) {
    final kind = ChartKind.values.asNameMap()[json['kind']];
    if (kind == null) return null;
    final period =
        ChartPeriod.values.asNameMap()[json['period']] ?? ChartPeriod.all;
    return ChartSpec(kind, uuid: json['uuid']! as String, period: period);
  }

  /// A screen's charts, in order, from its record in the database's
  /// `charts` store (`{"charts": [chart, …]}`); kinds this version doesn't
  /// know are skipped.
  static List<ChartSpec> listFromJson(Map<String, Object?> json) => [
    for (final chart in json['charts']! as List<Object?>)
      ?ChartSpec.fromJson(chart! as Map<String, Object?>),
  ];

  /// The record of a screen whose charts are [charts], in order.
  static Map<String, Object?> listToJson(List<ChartSpec> charts) => {
    'charts': [for (final chart in charts) chart.toJson()],
  };

  final ChartKind kind;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final ChartPeriod period;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'kind': kind.name,
    'period': period.name,
  };

  ChartSpec withPeriod(ChartPeriod period) =>
      ChartSpec(kind, uuid: uuid, period: period);

  @override
  bool operator ==(Object other) =>
      other is ChartSpec &&
      other.kind == kind &&
      other.uuid == uuid &&
      other.period == period;

  @override
  int get hashCode => Object.hash(kind, uuid, period);

  @override
  String toString() => 'ChartSpec(${kind.name}, ${period.name})';
}

/// A new chart of [kind], with a uuid of its own. Screens start with none.
ChartSpec newChart(ChartKind kind) => ChartSpec(kind, uuid: newUuid());
