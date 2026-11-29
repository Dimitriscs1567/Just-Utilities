import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chart_series.dart';
import '../models/chart_spec.dart';
import '../models/earnings.dart';
import '../models/fx_rates.dart';
import '../models/holdings.dart';
import '../models/price_history.dart';
import '../models/projection.dart';
import '../models/projection_math.dart';
import '../models/purchase.dart';
import '../models/quote.dart';
import '../models/split.dart';
import '../models/stock.dart';
import '../models/yearly_earnings.dart';
import '../repositories/price_cache.dart';
import '../repositories/stocks_repository.dart';
import '../services/prices/frankfurter.dart';
import '../services/prices/yahoo_finance.dart';
import 'database_provider.dart';
import 'today_providers.dart';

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

/// Whether stock [id] is in the database right now, for a page that opens
/// before the holdings have caught up with a new stock.
final stockExistsProvider = FutureProvider.autoDispose.family<bool, int>(
  (ref, id) async =>
      await ref.watch(stocksRepositoryProvider).stock(id) != null,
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

/// Every symbol's daily closes, by symbol.
final historiesProvider = StreamProvider<Map<String, PriceHistory>>(
  (ref) => ref.watch(priceCacheProvider).watchHistories(),
);

/// The charts on a screen, in order.
final chartSpecsProvider = StreamProvider.family<List<ChartSpec>, ChartScope>(
  (ref, scope) => ref.watch(stocksRepositoryProvider).watchCharts(scope),
);

/// Every screen's charts.
final allChartsProvider = StreamProvider<Map<ChartScope, List<ChartSpec>>>(
  (ref) => ref.watch(stocksRepositoryProvider).watchAllCharts(),
);

/// Every projection, in the order they were added.
final projectionsProvider = StreamProvider<List<Projection>>(
  (ref) => ref.watch(stocksRepositoryProvider).watchProjections(),
);

/// The holding of a stock screen; null for the overview or a stock that
/// isn't there.
StockHolding? _holdingOf(List<StockHolding> holdings, ChartScope scope) =>
    holdings.where((holding) => holding.stock.id == scope.stockId).firstOrNull;

/// What a screen's projections grow from: the overall in euros, or the
/// stock in its currency. Null for a stock that isn't there.
final projectionBaseProvider =
    FutureProvider.family<ProjectionBase?, ChartScope>((ref, scope) async {
      final today = ref.watch(todayProvider);
      if (scope.isOverview) {
        final (portfolio, rates) = await (
          ref.watch(portfolioProvider.future),
          ref.watch(fxRatesProvider.future),
        ).wait;
        return ProjectionBase.ofPortfolio(portfolio, rates, today);
      }
      final holding = _holdingOf(
        await ref.watch(holdingsProvider.future),
        scope,
      );
      return holding == null ? null : ProjectionBase.ofHolding(holding, today);
    });

/// A screen's earnings per calendar year: the overall's in euros, or the
/// stock's in its currency. Null when they can't be worked out yet.
final yearlyEarningsProvider =
    FutureProvider.family<List<YearEarnings>?, ChartScope>((ref, scope) async {
      final today = ref.watch(todayProvider);
      final histories = await ref.watch(historiesProvider.future);
      if (scope.isOverview) {
        final (portfolio, rates) = await (
          ref.watch(portfolioProvider.future),
          ref.watch(fxRatesProvider.future),
        ).wait;
        return portfolioYears(portfolio, histories, rates, today);
      }
      final holding = _holdingOf(
        await ref.watch(holdingsProvider.future),
        scope,
      );
      if (holding == null) return null;
      return holdingYears(holding, histories[holding.stock.symbol], today);
    });

/// What a screen's holdings earned over a period (to today), and their own
/// return in it: the overall's in euros, or the stock's in its currency.
/// Null without purchases, or when a price it needs is missing.
final periodEarningsProvider =
    FutureProvider.family<Earnings?, (ChartScope, ChartPeriod)>((
      ref,
      key,
    ) async {
      final (scope, period) = key;
      final today = ref.watch(todayProvider);
      final (histories, rates) = await (
        ref.watch(historiesProvider.future),
        ref.watch(fxRatesProvider.future),
      ).wait;
      final List<StockHolding> holdings;
      if (scope.isOverview) {
        holdings = (await ref.watch(portfolioProvider.future)).counted;
      } else {
        final holding = _holdingOf(
          await ref.watch(holdingsProvider.future),
          scope,
        );
        if (holding == null) return null;
        holdings = [holding];
      }
      if (holdings.every((holding) => holding.purchases.isEmpty)) return null;
      return earningsBetween(
        holdings: holdings,
        histories: histories,
        from: period.start(today),
        to: today,
        today: today,
        rates: rates,
        inEuro: scope.isOverview,
      );
    });

/// A screen's value and invested day by day over a period.
final valueSeriesProvider =
    FutureProvider.family<List<ValuePoint>, (ChartScope, ChartPeriod)>((
      ref,
      key,
    ) async {
      final (scope, period) = key;
      final today = ref.watch(todayProvider);
      final (histories, rates) = await (
        ref.watch(historiesProvider.future),
        ref.watch(fxRatesProvider.future),
      ).wait;
      final List<StockHolding> holdings;
      if (scope.isOverview) {
        holdings = (await ref.watch(portfolioProvider.future)).counted;
      } else {
        final holding = _holdingOf(
          await ref.watch(holdingsProvider.future),
          scope,
        );
        // Without a price there's no value to draw, only purchases.
        holdings = holding?.price == null ? const [] : [holding!];
      }
      return valueSeries(
        holdings: holdings,
        histories: histories,
        rates: rates,
        today: today,
        from: period.start(today),
        inEuro: scope.isOverview,
      );
    });
