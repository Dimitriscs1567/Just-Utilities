import '../shared/fx_rates.dart';
import 'purchase.dart';
import 'quote.dart';
import 'split.dart';
import 'stock.dart';

/// The shares [purchase] amounts to today: its shares times the ratio of
/// every split after its date. A split on the purchase date itself doesn't
/// count, since that day already trades at the new share count.
double adjustedShares(Purchase purchase, Iterable<Split> splits) {
  var shares = purchase.shares;
  for (final split in splits) {
    if (split.date.isAfter(purchase.date)) shares *= split.ratio;
  }
  return shares;
}

/// A purchase and how it's doing at the current price.
class PurchaseResult {
  const PurchaseResult({
    required this.purchase,
    required this.shares,
    required this.price,
  });

  final Purchase purchase;

  /// Shares owned now from this purchase (after any later splits).
  final double shares;

  /// The stock's current price; null before the first refresh.
  final double? price;

  /// The price paid per share, adjusted for later splits.
  double get buyPrice => purchase.amount / shares;

  double? get value => price == null ? null : shares * price!;

  double? get profit {
    final value = this.value;
    return value == null ? null : value - purchase.amount;
  }

  /// [profit] as a fraction of the amount paid, which is
  /// (price − buy price) ÷ buy price.
  double? get profitFraction {
    final profit = this.profit;
    return profit == null || purchase.amount == 0
        ? null
        : profit / purchase.amount;
  }
}

/// A stock with all its purchases (in date order) at its latest price, in
/// the stock's currency.
class StockHolding {
  factory StockHolding.of({
    required Stock stock,
    required Iterable<Purchase> purchases,
    Quote? quote,
    Iterable<Split> splits = const [],
  }) {
    final sorted = [...purchases]
      ..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        return byDate != 0 ? byDate : (a.id ?? 0).compareTo(b.id ?? 0);
      });
    return StockHolding._(stock, quote, [
      for (final purchase in sorted)
        PurchaseResult(
          purchase: purchase,
          shares: adjustedShares(purchase, splits),
          price: quote?.price,
        ),
    ]);
  }

  StockHolding._(this.stock, this.quote, List<PurchaseResult> purchases)
    : purchases = List.unmodifiable(purchases),
      shares = purchases.fold(0, (sum, p) => sum + p.shares),
      invested = purchases.fold(0, (sum, p) => sum + p.purchase.amount);

  final Stock stock;

  /// The latest price; null before the first refresh.
  final Quote? quote;

  final List<PurchaseResult> purchases;

  /// Shares owned now (after splits).
  final double shares;

  /// Everything paid for them.
  final double invested;

  double? get price => quote?.price;

  double? get value => price == null ? null : shares * price!;

  double? get profit {
    final value = this.value;
    return value == null ? null : value - invested;
  }

  /// [profit] as a fraction of [invested]: the sheet's "Total Profit".
  double? get profitFraction {
    final profit = this.profit;
    return profit == null || invested == 0 ? null : profit / invested;
  }

  /// How much the holding moved in the latest session.
  double? get dayChange {
    final change = quote?.change;
    return change == null ? null : shares * change;
  }

  double? get dayChangeFraction => quote?.changeFraction;
}

/// All holdings together in euros, at today's rates for both what was
/// invested and what it's worth (so currency moves don't show in the
/// profit).
class Portfolio {
  factory Portfolio.of(Iterable<StockHolding> holdings, FxRates? rates) {
    final counted = <StockHolding>[];
    final missing = <StockHolding>[];
    var invested = 0.0;
    var value = 0.0;
    double? dayChange = 0;
    for (final holding in holdings) {
      if (holding.shares == 0) continue;
      final currency = holding.stock.currency;
      final holdingValue = holding.value;
      final investedEuro = toEuro(holding.invested, currency, rates);
      final valueEuro = holdingValue == null
          ? null
          : toEuro(holdingValue, currency, rates);
      if (investedEuro == null || valueEuro == null) {
        missing.add(holding);
        continue;
      }
      counted.add(holding);
      invested += investedEuro;
      value += valueEuro;
      final change = holding.dayChange;
      final changeEuro = change == null
          ? null
          : toEuro(change, currency, rates);
      dayChange = changeEuro == null || dayChange == null
          ? null
          : dayChange + changeEuro;
    }
    return Portfolio._(
      counted: List.unmodifiable(counted),
      missing: List.unmodifiable(missing),
      invested: invested,
      value: value,
      dayChange: counted.isEmpty ? null : dayChange,
    );
  }

  const Portfolio._({
    required this.counted,
    required this.missing,
    required this.invested,
    required this.value,
    required this.dayChange,
  });

  /// Holdings in the totals: those with a price and a rate to euros.
  final List<StockHolding> counted;

  /// Holdings with shares left out of the totals: no price yet, or no rate
  /// for their currency.
  final List<StockHolding> missing;

  /// In euros.
  final double invested;

  /// In euros.
  final double value;

  /// In euros; null when a counted holding's change is unknown.
  final double? dayChange;

  double get profit => value - invested;

  double? get profitFraction => invested == 0 ? null : profit / invested;

  double? get dayChangeFraction {
    final change = dayChange;
    if (change == null || value - change == 0) return null;
    return change / (value - change);
  }
}
