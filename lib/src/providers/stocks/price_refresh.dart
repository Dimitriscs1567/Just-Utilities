import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shared/local_date.dart';
import '../../models/stocks/price_history.dart';
import '../../models/stocks/quote.dart';
import '../../models/stocks/yahoo_exception.dart';
import '../../services/prices/frankfurter.dart';
import '../shared/exchange_rates_providers.dart';
import 'stocks_providers.dart';

/// History reaches this many days before a stock's first purchase, so the
/// close before it is known (and a stock without purchases still gets its
/// previous close).
const historyMarginDays = 7;

/// An update re-fetches this many days before the last stored close, as the
/// latest closes may have been fetched while their market was open.
const refetchDays = 7;

/// How the price refresh went.
class PriceRefreshState {
  const PriceRefreshState({
    this.running = false,
    this.finishedAt,
    this.failures = const {},
  });

  /// [failures] key for the ECB rates.
  static const ratesKey = 'EUR rates';

  /// [failures] key for a refresh that failed as a whole.
  static const pricesKey = 'prices';

  final bool running;

  /// When the last refresh ended; null before the first one.
  final DateTime? finishedAt;

  /// What failed in the last refresh: a symbol (or [ratesKey]) and why.
  final Map<String, String> failures;
}

/// Fetches every stock's price and daily closes from Yahoo Finance, and the
/// ECB rates when a stock isn't in euros. It runs once when the app starts
/// (the provider is started with the app and kept for its lifetime) and
/// again on [refresh].
final priceRefreshProvider =
    NotifierProvider<PriceRefresher, PriceRefreshState>(PriceRefresher.new);

class PriceRefresher extends Notifier<PriceRefreshState> {
  Future<void>? _running;

  @override
  PriceRefreshState build() {
    Future.microtask(refresh);
    return const PriceRefreshState();
  }

  /// Refreshes everything; a call while a refresh runs waits for that one.
  Future<void> refresh() =>
      _running ??= _refresh().whenComplete(() => _running = null);

  /// Drops what the last refresh said failed (its stocks are gone).
  void forgetFailures() => state = PriceRefreshState(
    running: state.running,
    finishedAt: state.finishedAt,
  );

  Future<void> _refresh() async {
    state = PriceRefreshState(
      running: true,
      finishedAt: state.finishedAt,
      failures: state.failures,
    );
    final failures = <String, String>{};
    try {
      await _refreshAll(failures);
    } on Object catch (error) {
      debugPrint('Price refresh failed: $error');
      failures[PriceRefreshState.pricesKey] = "Couldn't refresh the prices";
    } finally {
      // Always ends, so the screens never stay on "Updating prices…".
      if (ref.mounted) {
        state = PriceRefreshState(
          finishedAt: DateTime.now().toUtc(),
          failures: failures,
        );
      }
    }
  }

  Future<void> _refreshAll(Map<String, String> failures) async {
    final repository = ref.read(stocksRepositoryProvider);
    final (stocks, purchases) = await (
      repository.stocks(),
      repository.purchases(),
    ).wait;
    if (!ref.mounted) return;

    final today = LocalDate.today();
    final firstPurchase = <int, LocalDate>{};
    for (final purchase in purchases) {
      final first = firstPurchase[purchase.stockId];
      if (first == null || purchase.date.isBefore(first)) {
        firstPurchase[purchase.stockId] = purchase.date;
      }
    }
    final historyFrom = <String, LocalDate>{};
    for (final stock in stocks) {
      final from = (firstPurchase[stock.id] ?? today).addDays(
        -historyMarginDays,
      );
      final current = historyFrom[stock.symbol];
      if (current == null || from.isBefore(current)) {
        historyFrom[stock.symbol] = from;
      }
    }

    await Future.wait([
      for (final MapEntry(key: symbol, value: from) in historyFrom.entries)
        _refreshSymbol(symbol, from, failures),
      if (stocks.any((stock) => stock.currency != 'EUR'))
        _refreshRates(failures),
    ]);
  }

  Future<void> _refreshSymbol(
    String symbol,
    LocalDate historyFrom,
    Map<String, String> failures,
  ) async {
    final cache = ref.read(priceCacheProvider);
    final yahoo = ref.read(yahooFinanceProvider);
    try {
      final (cached, cachedSplits) = await (
        cache.history(symbol),
        cache.splits(symbol),
      ).wait;
      final lastDate = cached?.lastDate;
      var update =
          cached != null &&
          lastDate != null &&
          !historyFrom.isBefore(cached.from);
      var from = update ? lastDate.addDays(-refetchDays) : historyFrom;
      var chart = await yahoo.chart(symbol, from: from);
      // A new split re-adjusts every earlier close, so fetch all of them.
      if (update && chart.splits.any((s) => !cachedSplits.contains(s))) {
        update = false;
        from = historyFrom;
        chart = await yahoo.chart(symbol, from: from);
      }

      final fetched = PriceHistory(
        symbol: symbol,
        currency: chart.currency,
        from: from,
        closes: chart.closes,
      );
      // Splits compare by value, so the set drops the ones fetched again.
      final splits = update
          ? {...cachedSplits, ...chart.splits}.toList()
          : [...chart.splits];
      splits.sort((a, b) => a.date.compareTo(b.date));
      await cache.savePrices(
        quote: Quote(
          symbol: symbol,
          currency: chart.currency,
          price: chart.price,
          previousClose: chart.previousClose,
          marketTime: chart.marketTime,
          fetchedAt: DateTime.now().toUtc(),
        ),
        history: update ? cached!.merge(fetched) : fetched,
        splits: splits,
      );
    } on YahooException catch (e) {
      failures[symbol] = e.message;
    } on Object catch (error) {
      // Also errors: one symbol must not stop the others.
      debugPrint('Refreshing $symbol failed: $error');
      failures[symbol] = "Couldn't refresh $symbol";
    }
  }

  Future<void> _refreshRates(Map<String, String> failures) async {
    final frankfurter = ref.read(frankfurterProvider);
    final rates = ref.read(exchangeRatesProvider);
    try {
      await rates.save(await frankfurter.latest());
    } on FxException catch (e) {
      failures[PriceRefreshState.ratesKey] = e.message;
    } on Object catch (error) {
      debugPrint('Refreshing the ECB rates failed: $error');
      failures[PriceRefreshState.ratesKey] = "Couldn't refresh the ECB rates";
    }
  }
}
