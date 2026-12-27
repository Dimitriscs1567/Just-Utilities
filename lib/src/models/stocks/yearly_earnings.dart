import '../shared/fx_rates.dart';
import '../shared/local_date.dart';
import 'earnings.dart';
import 'holdings.dart';
import 'price_history.dart';

/// What was earned in one calendar year, and how that comes about.
class YearEarnings {
  const YearEarnings({
    required this.year,
    required this.earnings,
    required this.complete,
    this.firstBuy,
  });

  final int year;

  /// From 1 January, or from [firstBuy], to the year's end or today.
  final Earnings earnings;

  /// False for the current year, whose figures run to today's price.
  final bool complete;

  /// The day of the very first purchase, in the year it was made: nothing
  /// was held on 1 January, so the year's figures start there. Null in the
  /// years after it.
  final LocalDate? firstBuy;

  @override
  String toString() =>
      'YearEarnings($year${complete ? '' : ' so far'}, $earnings'
      '${firstBuy == null ? '' : ', from $firstBuy'})';
}

/// [holding]'s earnings per year, from its first purchase's year to
/// [today]'s, in its currency. A finished year ends at its last close in
/// [history] (split-adjusted, like the shares); the current year at today's
/// price. Recomputed from the purchases each time, so a purchase added or
/// changed later moves its year and the ones after it. Null when the
/// history doesn't reach a year end it needs, or there's no price yet.
List<YearEarnings>? holdingYears(
  StockHolding holding,
  PriceHistory? history,
  LocalDate today,
) => _years([holding], {holding.stock.symbol: ?history}, today);

/// The overall's earnings per year in euros: the counted stocks' amounts
/// converted at today's rate (like the overall), so the years add up to the
/// overall profit, and their return together. Stocks whose years can't be
/// worked out are left out.
List<YearEarnings> portfolioYears(
  Portfolio portfolio,
  Map<String, PriceHistory> histories,
  FxRates? rates,
  LocalDate today,
) {
  final workable = [
    for (final holding in portfolio.counted)
      if (holdingYears(holding, histories[holding.stock.symbol], today) != null)
        holding,
  ];
  return _years(workable, histories, today, rates: rates, inEuro: true) ??
      const [];
}

List<YearEarnings>? _years(
  List<StockHolding> holdings,
  Map<String, PriceHistory> histories,
  LocalDate today, {
  FxRates? rates,
  bool inEuro = false,
}) {
  final starts = [
    for (final holding in holdings)
      if (holding.purchases.isNotEmpty) holding.purchases.first.purchase.date,
  ];
  if (starts.isEmpty) return const [];
  final firstBuy = starts.reduce((a, b) => a.isBefore(b) ? a : b);
  final years = <YearEarnings>[];
  for (var year = firstBuy.year; year <= today.year; year++) {
    final current = year == today.year;
    final earnings = earningsBetween(
      holdings: holdings,
      histories: histories,
      from: LocalDate(year, 1, 1),
      to: current ? today : LocalDate(year, 12, 31),
      today: today,
      rates: rates,
      inEuro: inEuro,
    );
    if (earnings == null) return null;
    years.add(
      YearEarnings(
        year: year,
        earnings: earnings,
        complete: !current,
        firstBuy: year == firstBuy.year ? firstBuy : null,
      ),
    );
  }
  return years;
}
