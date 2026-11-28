import '../../../core/local_date.dart';

/// Where charts and projections are shown: the overview or one stock.
class ChartScope {
  const ChartScope.overview() : stockId = null;

  const ChartScope.stock(int this.stockId);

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
  month1('1M'),
  month3('3M'),
  month6('6M'),
  ytd('YTD'),
  year1('1Y'),
  all('All');

  const ChartPeriod(this.label);

  final String label;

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
  const ChartSpec(this.kind, {this.period = ChartPeriod.all});

  /// Null for a kind this version doesn't know (from a newer one).
  static ChartSpec? fromJson(Map<String, Object?> json) {
    final kind = ChartKind.values.asNameMap()[json['kind']];
    if (kind == null) return null;
    final period =
        ChartPeriod.values.asNameMap()[json['period']] ?? ChartPeriod.all;
    return ChartSpec(kind, period: period);
  }

  final ChartKind kind;
  final ChartPeriod period;

  Map<String, Object?> toJson() => {'kind': kind.name, 'period': period.name};

  ChartSpec withPeriod(ChartPeriod period) => ChartSpec(kind, period: period);

  @override
  bool operator ==(Object other) =>
      other is ChartSpec && other.kind == kind && other.period == period;

  @override
  int get hashCode => Object.hash(kind, period);

  @override
  String toString() => 'ChartSpec(${kind.name}, ${period.name})';
}

/// The charts a screen starts with: value vs invested and yearly earnings on
/// the overview, profit per buy on a stock.
List<ChartSpec> defaultCharts(ChartScope scope) => scope.isOverview
    ? const [
        ChartSpec(ChartKind.valueVsInvested),
        ChartSpec(ChartKind.yearlyEarnings),
      ]
    : const [ChartSpec(ChartKind.profitPerBuy)];
