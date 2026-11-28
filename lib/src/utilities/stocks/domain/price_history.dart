import 'dart:collection';

import '../../../core/local_date.dart';

/// Daily closing prices of a symbol in its currency, as far back as [from].
///
/// Prices before a split are split-adjusted (Yahoo's history is). The
/// latest day's close may still be moving while its market is open.
class PriceHistory {
  PriceHistory({
    required this.symbol,
    required this.currency,
    required this.from,
    required Map<LocalDate, double> closes,
  }) : _closes = SplayTreeMap.of(closes);

  factory PriceHistory.fromJson(String symbol, Map<String, Object?> json) {
    final closes = json['closes']! as Map<String, Object?>;
    return PriceHistory(
      symbol: symbol,
      currency: json['currency']! as String,
      from: LocalDate.parse(json['from']! as String),
      closes: {
        for (final MapEntry(:key, :value) in closes.entries)
          LocalDate.parse(key): (value! as num).toDouble(),
      },
    );
  }

  final String symbol;
  final String currency;

  /// The first date the history was asked for (the first close is the first
  /// trading day on or after it).
  final LocalDate from;

  final SplayTreeMap<LocalDate, double> _closes;

  /// The closes in date order.
  Iterable<MapEntry<LocalDate, double>> get closes => _closes.entries;

  bool get isEmpty => _closes.isEmpty;

  LocalDate? get lastDate => _closes.isEmpty ? null : _closes.lastKey();

  /// The close on [date], or on the last trading day before it; null before
  /// the first close.
  double? closeOn(LocalDate date) {
    final exact = _closes[date];
    if (exact != null) return exact;
    final before = _closes.lastKeyBefore(date);
    return before == null ? null : _closes[before];
  }

  /// This history with [newer] laid over it: newer closes win, and it
  /// reaches back to the earlier of both [from]s.
  PriceHistory merge(PriceHistory newer) {
    return PriceHistory(
      symbol: symbol,
      currency: newer.currency,
      from: newer.from.isBefore(from) ? newer.from : from,
      closes: {..._closes, ...newer._closes},
    );
  }

  Map<String, Object?> toJson() => {
    'currency': currency,
    'from': from.toString(),
    'closes': {
      for (final MapEntry(:key, :value) in _closes.entries)
        key.toString(): value,
    },
  };
}
