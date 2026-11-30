import '../../models/stocks/price_history.dart';
import '../../models/stocks/quote.dart';
import '../../models/stocks/split.dart';
import '../../services/database/app_database.dart';

/// What Stocks' refreshes fetched, kept so the app shows the last prices
/// offline: quotes, daily closes and splits per symbol (the ECB rates are
/// shared: `ExchangeRates`). All of it can be fetched again, so it isn't
/// part of a backup.
class PriceCache {
  PriceCache(this._db);

  final AppDatabase _db;

  static const _quotes = Collection<String>('quotes');
  static const _history = Collection<String>('priceHistory');
  static const _splits = Collection<String>('splits');

  /// The latest quote of every symbol, by symbol.
  Stream<Map<String, Quote>> watchQuotes() => _db
      .watch(_quotes)
      .map(
        (records) => {for (final r in records) r.key: Quote.fromJson(r.value)},
      );

  Future<PriceHistory?> history(String symbol) async {
    final json = await _db.get(_history, symbol);
    return json == null ? null : PriceHistory.fromJson(symbol, json);
  }

  Stream<PriceHistory?> watchHistory(String symbol) => _db
      .watchRecord(_history, symbol)
      .map((json) => json == null ? null : PriceHistory.fromJson(symbol, json));

  /// Every symbol's daily closes, by symbol.
  Stream<Map<String, PriceHistory>> watchHistories() => _db
      .watch(_history)
      .map(
        (records) => {
          for (final r in records) r.key: PriceHistory.fromJson(r.key, r.value),
        },
      );

  /// Every symbol's splits, by symbol.
  Stream<Map<String, List<Split>>> watchSplits() => _db
      .watch(_splits)
      .map(
        (records) => {
          for (final r in records) r.key: Split.listFromJson(r.value),
        },
      );

  Future<List<Split>> splits(String symbol) async {
    final json = await _db.get(_splits, symbol);
    return json == null ? const [] : Split.listFromJson(json);
  }

  /// Saves one refresh of a symbol together, so nobody sees a quote without
  /// its history.
  Future<void> savePrices({
    required Quote quote,
    required PriceHistory history,
    required List<Split> splits,
  }) => _db.transaction((session) async {
    await session.put(_quotes, quote.symbol, quote.toJson());
    await session.put(_history, history.symbol, history.toJson());
    await session.put(_splits, quote.symbol, Split.listToJson(splits));
  });

  /// Drops everything fetched for Stocks: quotes, histories and splits.
  Future<void> deleteAll() => _db.transaction((session) async {
    await session.deleteWhere(_quotes);
    await session.deleteWhere(_history);
    await session.deleteWhere(_splits);
  });

  /// Removes everything kept for [symbol] (when no stock uses it anymore).
  Future<void> forget(String symbol) => _db.transaction((session) async {
    await session.delete(_quotes, symbol);
    await session.delete(_history, symbol);
    await session.delete(_splits, symbol);
  });
}
