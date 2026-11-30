import '../shared/fx_rates.dart';
import '../shared/local_date.dart';
import 'holdings.dart';
import 'price_history.dart';

/// A chart keeps at most this many points; longer series are thinned.
const maxChartPoints = 300;

/// What the holdings were worth and what had been put in, on one day.
class ValuePoint {
  const ValuePoint(this.date, this.value, this.invested);

  final LocalDate date;
  final double value;
  final double invested;

  /// (value − invested) ÷ invested; null before anything was invested.
  double? get profitFraction =>
      invested <= 0 ? null : (value - invested) / invested;
}

/// [holdings]' value and what had been invested, on every trading day from
/// [from] (or the first purchase) to [today], whose point uses today's
/// price. With [inEuro], amounts are converted at today's rates (the
/// overall); otherwise they stay in the holding's currency (one stock).
List<ValuePoint> valueSeries({
  required List<StockHolding> holdings,
  required Map<String, PriceHistory> histories,
  required FxRates? rates,
  required LocalDate today,
  LocalDate? from,
  bool inEuro = false,
}) {
  double convert(double amount, String currency) =>
      inEuro ? toEuro(amount, currency, rates) ?? 0 : amount;

  final buys = [
    for (final holding in holdings)
      for (final result in holding.purchases) (holding, result),
  ]..sort((a, b) => a.$2.purchase.date.compareTo(b.$2.purchase.date));
  if (buys.isEmpty) return const [];
  final first = buys.first.$2.purchase.date;
  final start = from == null || from.isBefore(first) ? first : from;

  final dates = <LocalDate>{today};
  for (final holding in holdings) {
    final closes =
        histories[holding.stock.symbol]?.closes ??
        const <MapEntry<LocalDate, double>>[];
    for (final entry in closes) {
      if (!entry.key.isBefore(start) && entry.key.isBefore(today)) {
        dates.add(entry.key);
      }
    }
  }
  final sorted = dates.toList()..sort();

  final points = <ValuePoint>[];
  for (final date in sorted) {
    var value = 0.0;
    var invested = 0.0;
    for (final holding in holdings) {
      var shares = 0.0;
      for (final result in holding.purchases) {
        if (result.purchase.date.isAfter(date)) break;
        shares += result.shares;
        invested += convert(result.purchase.amount, holding.stock.currency);
      }
      if (shares == 0) continue;
      final price = date == today
          ? holding.price ?? histories[holding.stock.symbol]?.closeOn(date)
          : histories[holding.stock.symbol]?.closeOn(date);
      if (price != null) {
        value += convert(shares * price, holding.stock.currency);
      }
    }
    points.add(ValuePoint(date, value, invested));
  }
  return thin(points);
}

/// A stock's daily closes from [from] to [today] (today at its current
/// price), and its purchases in that time at their split-adjusted prices.
({List<(LocalDate, double)> closes, List<(LocalDate, double)> buys})
priceWithBuys({
  required StockHolding holding,
  required PriceHistory? history,
  required LocalDate today,
  LocalDate? from,
}) {
  bool inPeriod(LocalDate date) =>
      (from == null || !date.isBefore(from)) && !date.isAfter(today);
  final closes = [
    for (final entry
        in history?.closes ?? const <MapEntry<LocalDate, double>>[])
      if (inPeriod(entry.key) && entry.key.isBefore(today))
        (entry.key, entry.value),
    if (holding.price case final price?) (today, price),
  ];
  return (
    closes: thin(closes),
    buys: [
      for (final result in holding.purchases)
        if (inPeriod(result.purchase.date))
          (result.purchase.date, result.buyPrice),
    ],
  );
}

/// Each purchase of [holdings] from [from] on, by date, with its profit
/// fraction at today's price (a fraction needs no currency).
List<(LocalDate, double)> profitPerBuy({
  required List<StockHolding> holdings,
  LocalDate? from,
}) {
  final points = [
    for (final holding in holdings)
      for (final result in holding.purchases)
        if (from == null || !result.purchase.date.isBefore(from))
          if (result.profitFraction case final profit?)
            (result.purchase.date, profit),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return points;
}

/// Each counted stock's share of the overall's value, largest first.
List<(StockHolding, double)> allocation(Portfolio portfolio, FxRates? rates) {
  final total = portfolio.value;
  if (total <= 0) return const [];
  final shares = [
    for (final holding in portfolio.counted)
      if (holding.value case final value?)
        (holding, (toEuro(value, holding.stock.currency, rates) ?? 0) / total),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return shares;
}

/// [points] with at most [maxChartPoints], evenly picked, always keeping
/// the first and the last.
List<T> thin<T>(List<T> points) {
  if (points.length <= maxChartPoints) return points;
  final step = (points.length - 1) / (maxChartPoints - 1);
  return [for (var i = 0; i < maxChartPoints; i++) points[(i * step).round()]];
}
