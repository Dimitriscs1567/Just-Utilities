import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shared/local_date.dart';
import '../../models/stocks/chart_spec.dart';
import '../../models/stocks/price_history.dart';
import '../../models/stocks/projection.dart';
import '../../models/stocks/purchase.dart';
import '../../models/stocks/quote.dart';
import '../../models/stocks/stock.dart';
import '../../models/stocks/symbol_match.dart';
import '../../models/stocks/yahoo_chart.dart';
import 'price_refresh.dart';
import 'stocks_providers.dart';

/// Kinds of Yahoo results that can be added: what you buy and hold.
const holdableKinds = {'EQUITY', 'ETF', 'MUTUALFUND'};

final stockActionsProvider = Provider<StockActions>(StockActions.new);

/// What the Stocks screens change: they go through here so the stored
/// prices follow.
class StockActions {
  StockActions(this._ref);

  final Ref _ref;

  /// Adds the stock behind [match] with what [chart] (asked for from
  /// [chartFrom]) says about it, and keeps the chart's price, so the stock
  /// shows it straight away. A symbol that's already there isn't added
  /// twice: its stock is returned.
  Future<Stock> addStock(
    SymbolMatch match,
    YahooChart chart, {
    required LocalDate chartFrom,
  }) async {
    final repository = _ref.read(stocksRepositoryProvider);
    final existing = await repository.stockWithSymbol(match.symbol);
    if (existing != null) return existing;
    final stock = await repository.addStock(
      Stock(
        symbol: match.symbol,
        name: chart.name,
        exchange: chart.exchange.isEmpty ? match.exchange : chart.exchange,
        currency: chart.currency,
      ),
    );
    await _ref
        .read(priceCacheProvider)
        .savePrices(
          quote: Quote(
            symbol: match.symbol,
            currency: chart.currency,
            price: chart.price,
            previousClose: chart.previousClose,
            marketTime: chart.marketTime,
            fetchedAt: DateTime.now().toUtc(),
          ),
          history: PriceHistory(
            symbol: match.symbol,
            currency: chart.currency,
            from: chartFrom,
            closes: chart.closes,
          ),
          splits: chart.splits,
        );
    return stock;
  }

  /// Deletes the stock, its purchases and its stored prices.
  Future<void> deleteStock(Stock stock) async {
    await _ref.read(stocksRepositoryProvider).deleteStock(stock.id!);
    await _ref.read(priceCacheProvider).forget(stock.symbol);
  }

  /// Deletes everything Stocks keeps on this device (when it's removed
  /// from home): the user's stocks, purchases, charts and projections, the
  /// fetched prices, and what the last refresh said failed.
  Future<void> deleteEverything() async {
    final refresher = _ref.read(priceRefreshProvider.notifier);
    await _ref.read(stocksRepositoryProvider).deleteAll();
    await _ref.read(priceCacheProvider).deleteAll();
    refresher.forgetFailures();
  }

  /// Saves a new or edited purchase. One dated before the stored price
  /// history starts a refresh, which fetches the missing history and any
  /// split in it.
  Future<void> savePurchase(Purchase purchase, Stock stock) async {
    final repository = _ref.read(stocksRepositoryProvider);
    if (purchase.id == null) {
      await repository.addPurchase(purchase);
    } else {
      await repository.updatePurchase(purchase);
    }
    final history = await _ref.read(priceCacheProvider).history(stock.symbol);
    final needed = purchase.date.addDays(-historyMarginDays);
    if (history == null || needed.isBefore(history.from)) {
      unawaited(_ref.read(priceRefreshProvider.notifier).refresh());
    }
  }

  Future<void> deletePurchase(Purchase purchase) =>
      _ref.read(stocksRepositoryProvider).deletePurchase(purchase.id!);

  /// Replaces the charts on [scope]'s screen (their order included).
  Future<void> saveCharts(ChartScope scope, List<ChartSpec> charts) =>
      _ref.read(stocksRepositoryProvider).saveCharts(scope, charts);

  Future<Projection> saveProjection(Projection projection) =>
      _ref.read(stocksRepositoryProvider).saveProjection(projection);

  Future<void> deleteProjection(Projection projection) =>
      _ref.read(stocksRepositoryProvider).deleteProjection(projection.id!);
}
