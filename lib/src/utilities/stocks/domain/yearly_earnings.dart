import '../../../core/local_date.dart';
import 'fx_rates.dart';
import 'holdings.dart';
import 'price_history.dart';

/// What was earned in one calendar year: the value at its end − the value
/// at its start − the money added during it.
class YearEarnings {
  const YearEarnings({
    required this.year,
    required this.earned,
    required this.complete,
  });

  final int year;
  final double earned;

  /// False for the current year, whose figure runs to today's price.
  final bool complete;

  @override
  String toString() =>
      'YearEarnings($year, $earned${complete ? '' : ' so far'})';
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
) {
  final purchases = holding.purchases;
  if (purchases.isEmpty) return const [];
  final years = <YearEarnings>[];
  var startValue = 0.0;
  for (
    var year = purchases.first.purchase.date.year;
    year <= today.year;
    year++
  ) {
    final current = year == today.year;
    final end = current ? today : LocalDate(year, 12, 31);
    final price = current ? holding.price : history?.closeOn(end);
    if (price == null) return null;
    var shares = 0.0;
    var added = 0.0;
    for (final result in purchases) {
      final date = result.purchase.date;
      if (date.isAfter(end)) break;
      shares += result.shares;
      if (date.year == year) added += result.purchase.amount;
    }
    final endValue = shares * price;
    years.add(
      YearEarnings(
        year: year,
        earned: endValue - startValue - added,
        complete: !current,
      ),
    );
    startValue = endValue;
  }
  return years;
}

/// The overall's earnings per year in euros: each counted stock's years
/// converted at today's rate (like the overall), so the years add up to the
/// overall profit. Stocks whose years can't be worked out are left out.
List<YearEarnings> portfolioYears(
  Portfolio portfolio,
  Map<String, PriceHistory> histories,
  FxRates? rates,
  LocalDate today,
) {
  final earned = <int, double>{};
  for (final holding in portfolio.counted) {
    final years = holdingYears(holding, histories[holding.stock.symbol], today);
    if (years == null) continue;
    for (final year in years) {
      final euros = toEuro(year.earned, holding.stock.currency, rates);
      if (euros == null) continue;
      earned[year.year] = (earned[year.year] ?? 0) + euros;
    }
  }
  final keys = earned.keys.toList()..sort();
  return [
    for (final year in keys)
      YearEarnings(
        year: year,
        earned: earned[year]!,
        complete: year < today.year,
      ),
  ];
}
