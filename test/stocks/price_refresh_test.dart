import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/stocks/purchase.dart';
import 'package:just_utilities/src/models/stocks/split.dart';
import 'package:just_utilities/src/models/stocks/stock.dart';
import 'package:just_utilities/src/providers/shared/database_provider.dart';
import 'package:just_utilities/src/providers/shared/exchange_rates_providers.dart';
import 'package:just_utilities/src/providers/stocks/price_refresh.dart';
import 'package:just_utilities/src/providers/stocks/stocks_providers.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';
import 'package:just_utilities/src/services/prices/frankfurter.dart';
import 'package:just_utilities/src/services/prices/yahoo_finance.dart';
import 'package:just_utilities/src/utils/ids.dart';

import '../support/fake_yahoo.dart';
import '../support/sheet_data.dart';

const vuaa = Stock(
  symbol: 'VUAA.DE',
  name: 'Vanguard S&P 500 UCITS ETF USD Accumulation',
  exchange: 'XETRA',
  currency: 'EUR',
);

final marketTime = DateTime.utc(2026, 11, 27, 16, 36);

/// Closes on the sheet's purchase dates plus the last two sessions.
final vuaaCloses = {
  for (final (date, amount, shares) in sheetRows)
    LocalDate.parse(date): amount / shares,
  LocalDate.parse('2026-11-26'): 127.66,
  LocalDate.parse('2026-11-27'): 128.98,
};

http.Response vuaaChart({
  List<Split> splits = const [],
  double price = 128.98,
}) => http.Response(
  chartBody(
    symbol: 'VUAA.DE',
    price: price,
    marketTime: marketTime,
    closes: {...vuaaCloses, LocalDate.parse('2026-11-27'): price},
    splits: splits,
  ),
  200,
);

void main() {
  late AppDatabase db;
  late RecordingClient yahooClient;
  late RecordingClient fxClient;
  late ProviderContainer container;
  late Future<http.Response> Function(http.Request) yahoo;
  late Future<http.Response> Function(http.Request) fx;

  setUp(() async {
    db = await MemoryDatabases().open();
    yahoo = (_) async => vuaaChart();
    fx = (_) async => http.Response(
      jsonEncode({
        'amount': 1,
        'base': 'EUR',
        'date': '2026-11-27',
        'rates': {'USD': 1.1},
      }),
      200,
    );
    yahooClient = RecordingClient((request) => yahoo(request));
    fxClient = RecordingClient((request) => fx(request));
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        yahooFinanceProvider.overrideWithValue(
          YahooFinance(client: yahooClient, baseUrl: 'https://yahoo.test'),
        ),
        frankfurterProvider.overrideWithValue(Frankfurter(client: fxClient)),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<Stock> addVuaaWithSheet() async {
    final repository = container.read(stocksRepositoryProvider);
    final stock = await repository.addStock(vuaa);
    for (final purchase in sheetPurchases(stock.id!)) {
      await repository.addPurchase(purchase);
    }
    return stock;
  }

  Future<void> refresh() =>
      container.read(priceRefreshProvider.notifier).refresh();

  // Riverpod pauses providers nobody listens to, and `read` doesn't listen,
  // so a stream provider read that way never gets its first value.
  Future<T> value<T>(ProviderListenable<Future<T>> provider) async {
    final subscription = container.listen(provider, (_, _) {});
    try {
      return await subscription.read();
    } finally {
      subscription.close();
    }
  }

  test(
    'starting it refreshes once; a refresh asked meanwhile joins it',
    () async {
      await addVuaaWithSheet();

      container.listen(priceRefreshProvider, (_, _) {});
      await refresh();

      expect(yahooClient.requests, hasLength(1));
      final state = container.read(priceRefreshProvider);
      expect(state.running, isFalse);
      expect(state.finishedAt, isNotNull);
      expect(state.failures, isEmpty);
    },
  );

  test('the first refresh fetches from a week before the first purchase and '
      'values the holdings', () async {
    await addVuaaWithSheet();

    await refresh();

    expect(
      yahooClient.requests.single.queryParameters['period1'],
      period(LocalDate.parse('2025-06-23')),
    );
    final quote = (await value(quotesProvider.future))['VUAA.DE']!;
    expect(quote.price, 128.98);
    expect(quote.previousClose, closeTo(127.66, 1e-9));
    expect(quote.marketTime, marketTime);
    final history = (await value(priceHistoryProvider('VUAA.DE').future))!;
    expect(history.from, LocalDate.parse('2025-06-23'));
    expect(
      history.closeOn(LocalDate.parse('2025-06-30')),
      closeTo(101.24, 1e-6),
    );

    final portfolio = await value(portfolioProvider.future);
    expect(portfolio.value, closeTo(8955.064587457, 1e-6));
    expect(portfolio.profit, closeTo(762.494587457, 1e-6));
    expect(portfolio.dayChange, closeTo(69.42986965 * 1.32, 1e-6));
    expect(fxClient.requests, isEmpty);
  });

  test('later refreshes fetch from a week before the last close and keep '
      'the older closes', () async {
    await addVuaaWithSheet();
    await refresh();

    yahoo = (_) async => vuaaChart(price: 130);
    await refresh();

    expect(yahooClient.requests, hasLength(2));
    expect(
      yahooClient.requests.last.queryParameters['period1'],
      period(LocalDate.parse('2026-11-20')),
    );
    final history = (await value(priceHistoryProvider('VUAA.DE').future))!;
    expect(history.from, LocalDate.parse('2025-06-23'));
    expect(
      history.closeOn(LocalDate.parse('2025-06-30')),
      closeTo(101.24, 1e-6),
    );
    expect(history.closeOn(LocalDate.parse('2026-11-27')), 130);
    final quote = (await value(quotesProvider.future))['VUAA.DE']!;
    expect(quote.price, 130);
  });

  test('a new split makes it fetch the whole history again', () async {
    await addVuaaWithSheet();
    await refresh();
    final split = Split(
      date: LocalDate.parse('2026-11-24'),
      numerator: 2,
      denominator: 1,
    );

    yahoo = (_) async => vuaaChart(splits: [split]);
    await refresh();

    expect(yahooClient.requests, hasLength(3));
    expect(
      yahooClient.requests[1].queryParameters['period1'],
      period(LocalDate.parse('2026-11-20')),
    );
    expect(
      yahooClient.requests[2].queryParameters['period1'],
      period(LocalDate.parse('2025-06-23')),
    );
    expect(await value(splitsProvider.future), {
      'VUAA.DE': [split],
    });
    // The 17 purchases before the split doubled; 25 Nov's came after it.
    final holding = (await value(holdingsProvider.future)).single;
    const lastShares = 4.19981805;
    expect(
      holding.shares,
      closeTo(2 * (69.42986965 - lastShares) + lastShares, 1e-9),
    );
  });

  test(
    'a symbol that fails is reported and the others still refresh',
    () async {
      await addVuaaWithSheet();
      final repository = container.read(stocksRepositoryProvider);
      await repository.addStock(vuaa.copyWith(symbol: 'NOPE.XX'));
      yahoo = (request) async => request.url.path.endsWith('NOPE.XX')
          ? http.Response(notFoundBody, 404)
          : vuaaChart();

      await refresh();

      expect(container.read(priceRefreshProvider).failures, {
        'NOPE.XX': 'No data found, symbol may be delisted',
      });
      expect((await value(quotesProvider.future)).keys, ['VUAA.DE']);
    },
  );

  test('the ECB rates are fetched when a stock is not in euros', () async {
    final repository = container.read(stocksRepositoryProvider);
    final aapl = await repository.addStock(
      vuaa.copyWith(symbol: 'AAPL', exchange: 'NasdaqGS', currency: 'USD'),
    );
    await repository.addPurchase(
      Purchase(
        uuid: newUuid(),
        stockId: aapl.id!,
        date: LocalDate.parse('2026-01-05'),
        amount: 1000,
        shares: 5,
      ),
    );
    yahoo = (_) async => http.Response(
      chartBody(
        symbol: 'AAPL',
        currency: 'USD',
        gmtoffset: -18000,
        price: 220,
        marketTime: marketTime,
        closes: {
          LocalDate.parse('2026-11-26'): 200,
          LocalDate.parse('2026-11-27'): 220,
        },
      ),
      200,
    );

    await refresh();

    expect(fxClient.requests, hasLength(1));
    expect((await value(fxRatesProvider.future))!.perEuro, {'USD': 1.1});
    final portfolio = await value(portfolioProvider.future);
    expect(portfolio.invested, closeTo(1000 / 1.1, 1e-9));
    expect(portfolio.value, closeTo(1100 / 1.1, 1e-9));

    fx = (_) async => http.Response('', 500);
    await refresh();
    expect(container.read(priceRefreshProvider).failures, {
      PriceRefreshState.ratesKey: 'The ECB rates answered 500',
    });
  });

  test('without stocks nothing is fetched', () async {
    await refresh();

    expect(yahooClient.requests, isEmpty);
    expect(fxClient.requests, isEmpty);
    expect(container.read(priceRefreshProvider).finishedAt, isNotNull);
  });
}
