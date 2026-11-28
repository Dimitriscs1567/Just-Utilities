import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../data/price_cache.dart';
import '../data/stocks_repository.dart';
import '../domain/fx_rates.dart';
import '../domain/holdings.dart';
import '../domain/price_history.dart';
import '../domain/purchase.dart';
import '../domain/quote.dart';
import '../domain/split.dart';
import '../domain/stock.dart';
import '../services/frankfurter.dart';
import '../services/yahoo_finance.dart';

final stocksRepositoryProvider = Provider<StocksRepository>(
  (ref) => StocksRepository(ref.watch(databaseProvider)),
);

final priceCacheProvider = Provider<PriceCache>(
  (ref) => PriceCache(ref.watch(databaseProvider)),
);

final yahooFinanceProvider = Provider<YahooFinance>((ref) {
  final yahoo = YahooFinance();
  ref.onDispose(yahoo.close);
  return yahoo;
});

final frankfurterProvider = Provider<Frankfurter>((ref) {
  final frankfurter = Frankfurter();
  ref.onDispose(frankfurter.close);
  return frankfurter;
});

/// Stocks in the order they were added.
final stocksProvider = StreamProvider<List<Stock>>(
  (ref) => ref.watch(stocksRepositoryProvider).watchStocks(),
);

/// Every purchase, by date.
final purchasesProvider = StreamProvider<List<Purchase>>(
  (ref) => ref.watch(stocksRepositoryProvider).watchPurchases(),
);

/// The latest quote of every symbol, by symbol.
final quotesProvider = StreamProvider<Map<String, Quote>>(
  (ref) => ref.watch(priceCacheProvider).watchQuotes(),
);

/// Every symbol's splits, by symbol.
final splitsProvider = StreamProvider<Map<String, List<Split>>>(
  (ref) => ref.watch(priceCacheProvider).watchSplits(),
);

/// The latest ECB rates; null until first fetched (only needed for stocks
/// that aren't in euros).
final fxRatesProvider = StreamProvider<FxRates?>(
  (ref) => ref.watch(priceCacheProvider).watchFxRates(),
);

/// A symbol's daily closes.
final priceHistoryProvider = StreamProvider.family<PriceHistory?, String>(
  (ref, symbol) => ref.watch(priceCacheProvider).watchHistory(symbol),
);

/// Every stock with its purchases at the latest price.
final holdingsProvider = FutureProvider<List<StockHolding>>((ref) async {
  final (stocks, purchases, quotes, splits) = await (
    ref.watch(stocksProvider.future),
    ref.watch(purchasesProvider.future),
    ref.watch(quotesProvider.future),
    ref.watch(splitsProvider.future),
  ).wait;
  return [
    for (final stock in stocks)
      StockHolding.of(
        stock: stock,
        purchases: purchases.where((p) => p.stockId == stock.id),
        quote: quotes[stock.symbol],
        splits: splits[stock.symbol] ?? const [],
      ),
  ];
});

/// All holdings together in euros.
final portfolioProvider = FutureProvider<Portfolio>((ref) async {
  final (holdings, rates) = await (
    ref.watch(holdingsProvider.future),
    ref.watch(fxRatesProvider.future),
  ).wait;
  return Portfolio.of(holdings, rates);
});
