import 'package:just_utilities/src/models/shared/chart_period.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/stocks/chart_spec.dart';
import 'package:just_utilities/src/models/stocks/price_history.dart';
import 'package:just_utilities/src/models/stocks/quote.dart';
import 'package:just_utilities/src/models/stocks/stock.dart';
import 'package:just_utilities/src/repositories/stocks/price_cache.dart';
import 'package:just_utilities/src/repositories/stocks/stocks_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';

import 'sheet_data.dart';

const vuaa = Stock(
  symbol: 'VUAA.DE',
  name: 'Vanguard S&P 500 UCITS ETF USD Accumulation',
  exchange: 'XETRA',
  currency: 'EUR',
);

/// Puts charts of [kinds] on [scope]'s screen, with [period] (screens start
/// with none).
Future<void> seedCharts(
  AppDatabase db,
  ChartScope scope,
  List<ChartKind> kinds, {
  ChartPeriod period = ChartPeriod.all,
}) => StocksRepository(db).saveCharts(scope, [
  for (final kind in kinds) newChart(kind).withPeriod(period),
]);

/// VUAA (stock 1) with the sheet's purchases and a stored price.
Future<void> Function(AppDatabase) seedVuaa({bool purchases = true}) =>
    (db) async {
      final repository = StocksRepository(db);
      final stock = await repository.addStock(vuaa);
      if (purchases) {
        for (final purchase in sheetPurchases(stock.id!)) {
          await repository.addPurchase(purchase);
        }
      }
      final now = DateTime.now().toUtc();
      await PriceCache(db).savePrices(
        quote: Quote(
          symbol: 'VUAA.DE',
          currency: 'EUR',
          price: 129.28,
          previousClose: 128.28,
          marketTime: now,
          fetchedAt: now,
        ),
        history: PriceHistory(
          symbol: 'VUAA.DE',
          currency: 'EUR',
          from: LocalDate.parse('2025-06-23'),
          closes: {
            LocalDate.parse('2025-12-30'): 112.79,
            const LocalDate(2026, 11, 28): 129.28,
          },
        ),
        splits: const [],
      );
    };
