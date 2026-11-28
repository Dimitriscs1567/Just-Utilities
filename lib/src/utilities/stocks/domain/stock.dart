/// A stock (or ETF) the user holds, identified by its Yahoo Finance symbol.
class Stock {
  const Stock({
    this.id,
    required this.symbol,
    required this.name,
    required this.exchange,
    required this.currency,
  });

  factory Stock.fromJson(int id, Map<String, Object?> json) => Stock(
    id: id,
    symbol: json['symbol']! as String,
    name: json['name']! as String,
    exchange: json['exchange']! as String,
    currency: json['currency']! as String,
  );

  /// The database key; null until saved.
  final int? id;

  /// Yahoo Finance symbol, e.g. `VUAA.DE` (VUAA on Xetra).
  final String symbol;

  /// Full name, e.g. "Vanguard S&P 500 UCITS ETF USD Accumulation".
  final String name;

  /// Exchange name, e.g. "XETRA".
  final String exchange;

  /// ISO 4217 code of its prices and of the purchases' amounts, e.g. `EUR`.
  final String currency;

  /// The symbol without its exchange suffix (`VUAA` for `VUAA.DE`), the way
  /// the screens title a stock.
  String get ticker => symbol.split('.').first;

  Map<String, Object?> toJson() => {
    'symbol': symbol,
    'name': name,
    'exchange': exchange,
    'currency': currency,
  };

  Stock copyWith({
    int? id,
    String? symbol,
    String? name,
    String? exchange,
    String? currency,
  }) {
    return Stock(
      id: id ?? this.id,
      symbol: symbol ?? this.symbol,
      name: name ?? this.name,
      exchange: exchange ?? this.exchange,
      currency: currency ?? this.currency,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Stock &&
      other.id == id &&
      other.symbol == symbol &&
      other.name == name &&
      other.exchange == exchange &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(id, symbol, name, exchange, currency);

  @override
  String toString() => 'Stock($id, $symbol)';
}
