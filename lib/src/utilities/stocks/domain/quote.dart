/// The latest price of a symbol, from the last refresh.
class Quote {
  const Quote({
    required this.symbol,
    required this.currency,
    required this.price,
    required this.previousClose,
    required this.marketTime,
    required this.fetchedAt,
  });

  factory Quote.fromJson(Map<String, Object?> json) => Quote(
    symbol: json['symbol']! as String,
    currency: json['currency']! as String,
    price: (json['price']! as num).toDouble(),
    previousClose: (json['previousClose'] as num?)?.toDouble(),
    marketTime: DateTime.fromMillisecondsSinceEpoch(
      json['marketTime']! as int,
      isUtc: true,
    ),
    fetchedAt: DateTime.fromMillisecondsSinceEpoch(
      json['fetchedAt']! as int,
      isUtc: true,
    ),
  );

  final String symbol;
  final String currency;
  final double price;

  /// The close of the session before the one [price] belongs to; null when
  /// unknown.
  final double? previousClose;

  /// When [price] was set on the exchange (UTC).
  final DateTime marketTime;

  /// When the app fetched it (UTC).
  final DateTime fetchedAt;

  /// The price change of the latest session.
  double? get change => previousClose == null ? null : price - previousClose!;

  /// [change] as a fraction of the previous close (0.01 = 1 %).
  double? get changeFraction {
    final previous = previousClose;
    if (previous == null || previous == 0) return null;
    return (price - previous) / previous;
  }

  Map<String, Object?> toJson() => {
    'symbol': symbol,
    'currency': currency,
    'price': price,
    'previousClose': previousClose,
    'marketTime': marketTime.millisecondsSinceEpoch,
    'fetchedAt': fetchedAt.millisecondsSinceEpoch,
  };

  @override
  bool operator ==(Object other) =>
      other is Quote &&
      other.symbol == symbol &&
      other.currency == currency &&
      other.price == price &&
      other.previousClose == previousClose &&
      other.marketTime == marketTime &&
      other.fetchedAt == fetchedAt;

  @override
  int get hashCode => Object.hash(
    symbol,
    currency,
    price,
    previousClose,
    marketTime,
    fetchedAt,
  );

  @override
  String toString() => 'Quote($symbol $price $currency at $marketTime)';
}
