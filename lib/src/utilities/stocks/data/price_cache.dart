import 'package:sembast/sembast.dart';

import '../domain/fx_rates.dart';
import '../domain/price_history.dart';
import '../domain/quote.dart';
import '../domain/split.dart';

/// What the refreshes fetched, kept so the app shows the last prices
/// offline: quotes, daily closes and splits per symbol, and the ECB rates.
/// All of it can be fetched again, so it isn't part of a backup.
class PriceCache {
  PriceCache(this._db);

  final Database _db;

  static final _quotes = stringMapStoreFactory.store('quotes');
  static final _history = stringMapStoreFactory.store('priceHistory');
  static final _splits = stringMapStoreFactory.store('splits');
  static final _fxRates = stringMapStoreFactory.store('fxRates');
  static const _latestRates = 'latest';

  /// The latest quote of every symbol, by symbol.
  Stream<Map<String, Quote>> watchQuotes() => _quotes
      .query()
      .onSnapshots(_db)
      .map(
        (records) => {for (final r in records) r.key: Quote.fromJson(r.value)},
      );

  Future<PriceHistory?> history(String symbol) async {
    final json = await _history.record(symbol).get(_db);
    return json == null ? null : PriceHistory.fromJson(symbol, json);
  }

  Stream<PriceHistory?> watchHistory(String symbol) => _history
      .record(symbol)
      .onSnapshot(_db)
      .map(
        (record) =>
            record == null ? null : PriceHistory.fromJson(symbol, record.value),
      );

  /// Every symbol's daily closes, by symbol.
  Stream<Map<String, PriceHistory>> watchHistories() => _history
      .query()
      .onSnapshots(_db)
      .map(
        (records) => {
          for (final r in records) r.key: PriceHistory.fromJson(r.key, r.value),
        },
      );

  /// Every symbol's splits, by symbol.
  Stream<Map<String, List<Split>>> watchSplits() => _splits
      .query()
      .onSnapshots(_db)
      .map(
        (records) => {for (final r in records) r.key: _splitsFromJson(r.value)},
      );

  Future<List<Split>> splits(String symbol) async {
    final json = await _splits.record(symbol).get(_db);
    return json == null ? const [] : _splitsFromJson(json);
  }

  /// Saves one refresh of a symbol together, so nobody sees a quote without
  /// its history.
  Future<void> savePrices({
    required Quote quote,
    required PriceHistory history,
    required List<Split> splits,
  }) => _db.transaction((txn) async {
    await _quotes.record(quote.symbol).put(txn, quote.toJson());
    await _history.record(history.symbol).put(txn, history.toJson());
    await _splits.record(quote.symbol).put(txn, {
      'splits': [for (final split in splits) split.toJson()],
    });
  });

  /// Drops everything fetched: quotes, histories, splits and rates.
  Future<void> deleteAll() => _db.transaction((txn) async {
    await _quotes.delete(txn);
    await _history.delete(txn);
    await _splits.delete(txn);
    await _fxRates.delete(txn);
  });

  /// Removes everything kept for [symbol] (when no stock uses it anymore).
  Future<void> forget(String symbol) => _db.transaction((txn) async {
    await _quotes.record(symbol).delete(txn);
    await _history.record(symbol).delete(txn);
    await _splits.record(symbol).delete(txn);
  });

  Stream<FxRates?> watchFxRates() => _fxRates
      .record(_latestRates)
      .onSnapshot(_db)
      .map((record) => record == null ? null : FxRates.fromJson(record.value));

  Future<void> saveFxRates(FxRates rates) =>
      _fxRates.record(_latestRates).put(_db, rates.toJson());

  static List<Split> _splitsFromJson(Map<String, Object?> json) => [
    for (final split in json['splits']! as List<Object?>)
      Split.fromJson(split! as Map<String, Object?>),
  ];
}
