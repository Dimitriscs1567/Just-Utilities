import '../shared/fx_rates.dart';
import '../shared/local_date.dart';
import 'holdings.dart';
import 'price_history.dart';

/// What holdings earned over some days, and how the investment itself did
/// in them.
class Earnings {
  const Earnings({required this.earned, required this.growth});

  /// The value at the end − the value at the start − the money added in
  /// between.
  final double earned;

  /// The investment's own return: time-weighted, so money added in between
  /// doesn't move it. With one stock it's the price change from the start
  /// (or from its first buy in the days) to the end. Null when nothing was
  /// held.
  final double? growth;

  @override
  String toString() => 'Earnings($earned, $growth)';
}

/// [holdings]' earnings from the start of [from] (null: from their first
/// purchase) to the end of [to]. A stock held before [from] starts at its
/// last close before it; each ends at its last close on or before [to], or
/// at its current price when [to] is [today]. Closes, prices and shares are
/// split-adjusted alike. With [inEuro], amounts are converted at today's
/// [rates] (the overall). Null when a price it needs is missing.
///
/// The return chains the stretches between purchases: at each purchase the
/// holdings are valued with the bought stock at its buy price and the
/// others at their last close before that day, so with one stock it's
/// exactly its price change.
Earnings? earningsBetween({
  required List<StockHolding> holdings,
  required Map<String, PriceHistory> histories,
  required LocalDate? from,
  required LocalDate to,
  required LocalDate today,
  FxRates? rates,
  bool inEuro = false,
}) {
  double convert(double amount, StockHolding holding) =>
      inEuro ? toEuro(amount, holding.stock.currency, rates) ?? 0 : amount;

  final shares = <StockHolding, double>{};
  final prices = <StockHolding, double>{};
  final endPrices = <StockHolding, double>{};
  final buys = <(int, StockHolding, PurchaseResult)>[];
  var earned = 0.0;
  for (final holding in holdings) {
    final history = histories[holding.stock.symbol];
    var held = 0.0;
    var heldAtEnd = 0.0;
    var added = 0.0;
    for (final result in holding.purchases) {
      final date = result.purchase.date;
      if (date.isAfter(to)) break;
      heldAtEnd += result.shares;
      if (from != null && date.isBefore(from)) {
        held += result.shares;
      } else {
        added += result.purchase.amount;
        buys.add((buys.length, holding, result));
      }
    }
    if (heldAtEnd == 0) continue;
    final endPrice = to == today ? holding.price : history?.closeOn(to);
    if (endPrice == null) return null;
    endPrices[holding] = endPrice;
    var startValue = 0.0;
    if (held > 0) {
      final startPrice = history?.closeOn(from!.addDays(-1));
      if (startPrice == null) return null;
      shares[holding] = held;
      prices[holding] = startPrice;
      startValue = held * startPrice;
    }
    earned += convert(heldAtEnd * endPrice - startValue - added, holding);
  }

  double value() {
    var total = 0.0;
    for (final MapEntry(key: holding, value: count) in shares.entries) {
      total += convert(count * prices[holding]!, holding);
    }
    return total;
  }

  // Purchases by date; those of one day in the order they were listed.
  buys.sort((a, b) {
    final byDate = a.$3.purchase.date.compareTo(b.$3.purchase.date);
    return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
  });
  var growth = 1.0;
  var last = value();
  LocalDate? day;
  for (final (_, holding, result) in buys) {
    final date = result.purchase.date;
    if (date != day) {
      day = date;
      for (final held in shares.keys) {
        final close = histories[held.stock.symbol]?.closeOn(date.addDays(-1));
        if (close != null) prices[held] = close;
      }
    }
    prices[holding] = result.buyPrice;
    final before = value();
    if (last > 0) growth *= before / last;
    shares[holding] = (shares[holding] ?? 0) + result.shares;
    last = value();
  }
  prices.addAll(endPrices);
  return Earnings(
    earned: earned,
    growth: last > 0 ? growth * value() / last - 1 : null,
  );
}
