import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/core/ids.dart';
import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/utilities/stocks/data/price_cache.dart';
import 'package:just_utilities/src/utilities/stocks/data/stocks_repository.dart';
import 'package:just_utilities/src/utilities/stocks/domain/chart_spec.dart';
import 'package:just_utilities/src/utilities/stocks/domain/price_history.dart';
import 'package:just_utilities/src/utilities/stocks/domain/projection.dart';
import 'package:just_utilities/src/utilities/stocks/domain/purchase.dart';
import 'package:just_utilities/src/utilities/stocks/domain/quote.dart';
import 'package:just_utilities/src/utilities/stocks/domain/split.dart';
import 'package:just_utilities/src/utilities/stocks/domain/stock.dart';
import 'package:sembast/sembast_memory.dart';

import '../support/sheet_data.dart';

const vuaa = Stock(
  symbol: 'VUAA.DE',
  name: 'Vanguard S&P 500 UCITS ETF USD Accumulation',
  exchange: 'XETRA',
  currency: 'EUR',
);

List<ChartKind> kinds(List<ChartSpec> charts) => [
  for (final chart in charts) chart.kind,
];

void main() {
  late Database db;
  late StocksRepository repository;

  setUp(() async {
    db = await newDatabaseFactoryMemory().openDatabase('test.db');
    repository = StocksRepository(db);
  });

  tearDown(() => db.close());

  test('stocks and purchases are saved and read back', () async {
    final stock = await repository.addStock(vuaa);
    for (final purchase in sheetPurchases(stock.id!).reversed) {
      await repository.addPurchase(purchase);
    }

    expect(await repository.stocks(), [stock]);
    expect(await repository.stockWithSymbol('VUAA.DE'), stock);
    expect(await repository.stockWithSymbol('VUAA.MI'), isNull);
    final purchases = await repository.purchases();
    expect(purchases, hasLength(18));
    expect(purchases.first.date, LocalDate.parse('2025-06-30'));
    expect(purchases.last.date, LocalDate.parse('2026-11-25'));
    expect(purchases.last.shares, 4.19981805);
  });

  test('edits replace the stored records', () async {
    final stock = await repository.addStock(vuaa);
    final purchase = await repository.addPurchase(sheetPurchases(stock.id!)[0]);

    await repository.updateStock(stock.copyWith(name: 'VUAA'));
    await repository.updatePurchase(purchase.copyWith(amount: 101));

    expect((await repository.stocks()).single.name, 'VUAA');
    expect((await repository.purchases()).single.amount, 101);
    await repository.deletePurchase(purchase.id!);
    expect(await repository.purchases(), isEmpty);
  });

  test('deleting a stock deletes its purchases, not the others', () async {
    final first = await repository.addStock(vuaa);
    final second = await repository.addStock(
      vuaa.copyWith(symbol: 'VUAA.MI', exchange: 'Milan'),
    );
    await repository.addPurchase(sheetPurchases(first.id!)[0]);
    await repository.addPurchase(sheetPurchases(second.id!)[1]);

    await repository.deleteStock(first.id!);

    expect(await repository.stocks(), [second]);
    expect((await repository.purchases()).single.stockId, second.id);
  });

  test('the streams follow changes', () async {
    final stocks = repository.watchStocks();
    final purchases = repository.watchPurchases();
    expect(await stocks.first, isEmpty);

    final stock = await repository.addStock(vuaa);
    await repository.addPurchase(sheetPurchases(stock.id!)[2]);

    expect(await repository.watchStocks().first, [stock]);
    expect(await purchases.first, hasLength(1));
  });

  test('the price cache keeps quotes, history and splits per symbol', () async {
    final cache = PriceCache(db);
    final quote = Quote(
      symbol: 'VUAA.DE',
      currency: 'EUR',
      price: 128.98,
      previousClose: 127.66,
      marketTime: DateTime.utc(2026, 11, 27, 16, 36),
      fetchedAt: DateTime.utc(2026, 11, 28, 9),
    );
    final history = PriceHistory(
      symbol: 'VUAA.DE',
      currency: 'EUR',
      from: LocalDate.parse('2026-11-20'),
      closes: {
        LocalDate.parse('2026-11-27'): 128.98,
        LocalDate.parse('2026-11-26'): 127.66,
      },
    );
    final splits = [
      Split(date: LocalDate.parse('2024-06-10'), numerator: 10, denominator: 1),
    ];

    await cache.savePrices(quote: quote, history: history, splits: splits);

    expect(await cache.watchQuotes().first, {'VUAA.DE': quote});
    final stored = (await cache.history('VUAA.DE'))!;
    expect(stored.from, history.from);
    expect(stored.closes.map((e) => e.key.toString()), [
      '2026-11-26',
      '2026-11-27',
    ]);
    expect(stored.closeOn(LocalDate.parse('2026-11-28')), 128.98);
    expect(stored.closeOn(LocalDate.parse('2026-11-19')), isNull);
    expect(await cache.splits('VUAA.DE'), splits);

    await cache.forget('VUAA.DE');
    expect(await cache.watchQuotes().first, isEmpty);
    expect(await cache.history('VUAA.DE'), isNull);
    expect(await cache.splits('VUAA.DE'), isEmpty);
  });

  test('a screen has no charts until some are saved, and charts keep what '
      'is set', () async {
    expect(
      await repository.watchCharts(const ChartScope.overview()).first,
      isEmpty,
    );
    final stock = await repository.addStock(vuaa);
    expect(
      await repository.watchCharts(ChartScope.stock(stock.id!)).first,
      isEmpty,
    );

    final charts = [
      newChart(ChartKind.allocation),
      newChart(ChartKind.profitOverTime).withPeriod(ChartPeriod.ytd),
    ];
    await repository.saveCharts(const ChartScope.overview(), charts);

    expect(
      await repository.watchCharts(const ChartScope.overview()).first,
      charts,
    );
  });

  test('Stocks has data once it has a stock or a projection (charts alone '
      "don't count), and deleting all of it leaves nothing", () async {
    expect(await repository.hasData(), isFalse);
    await repository.saveCharts(const ChartScope.overview(), [
      newChart(ChartKind.allocation),
    ]);
    expect(await repository.hasData(), isFalse);
    await repository.saveProjection(
      Projection(
        uuid: newUuid(),
        name: 'Overall',
        targetDate: LocalDate.parse('2040-09-01'),
        method: GrowthMethod.holdingTime,
      ),
    );
    expect(await repository.hasData(), isTrue);
    final stock = await repository.addStock(vuaa);
    for (final purchase in sheetPurchases(stock.id!)) {
      await repository.addPurchase(purchase);
    }
    final cache = PriceCache(db);
    await cache.savePrices(
      quote: Quote(
        symbol: 'VUAA.DE',
        currency: 'EUR',
        price: 129.28,
        previousClose: 128.28,
        marketTime: DateTime.utc(2026, 11, 27, 16, 36),
        fetchedAt: DateTime.utc(2026, 11, 28, 9),
      ),
      history: PriceHistory(
        symbol: 'VUAA.DE',
        currency: 'EUR',
        from: LocalDate.parse('2025-06-23'),
        closes: {LocalDate.parse('2025-12-30'): 112.79},
      ),
      splits: const [],
    );

    await repository.deleteAll();
    await cache.deleteAll();

    expect(await repository.hasData(), isFalse);
    final data = await repository.data();
    expect(data.stocks, isEmpty);
    expect(data.purchases, isEmpty);
    expect(data.charts, isEmpty);
    expect(data.projections, isEmpty);
    expect(await cache.watchQuotes().first, isEmpty);
    expect(await cache.history('VUAA.DE'), isNull);
  });

  test('deleting a stock deletes its charts and projections, not the '
      "overall's", () async {
    final stock = await repository.addStock(vuaa);
    final scope = ChartScope.stock(stock.id!);
    await repository.saveCharts(scope, [newChart(ChartKind.allocation)]);
    await repository.saveCharts(const ChartScope.overview(), const []);
    final target = LocalDate.parse('2040-09-01');
    await repository.saveProjection(
      Projection(
        uuid: newUuid(),
        name: 'VUAA',
        stockId: stock.id,
        targetDate: target,
        method: GrowthMethod.holdingTime,
      ),
    );
    final overall = await repository.saveProjection(
      Projection(
        uuid: newUuid(),
        name: 'Overall',
        targetDate: target,
        method: GrowthMethod.fixedRate,
        fixedRate: 0.08,
      ),
    );

    await repository.deleteStock(stock.id!);

    expect(await repository.watchProjections().first, [overall]);
    expect(await repository.watchCharts(scope).first, isEmpty);
    expect(
      await repository.watchCharts(const ChartScope.overview()).first,
      isEmpty,
    );
  });

  test('projections are saved, edited and deleted', () async {
    final saved = await repository.saveProjection(
      Projection(
        uuid: newUuid(),
        name: 'At 50',
        targetDate: LocalDate.parse('2040-09-01'),
        method: GrowthMethod.fixedRate,
        fixedRate: 0.08,
        monthly: 500,
      ),
    );
    expect(saved.id, isNotNull);

    await repository.saveProjection(
      Projection(
        id: saved.id,
        uuid: saved.uuid,
        name: 'At 50 · 7%',
        targetDate: saved.targetDate,
        method: GrowthMethod.fixedRate,
        fixedRate: 0.07,
      ),
    );
    final edited = (await repository.watchProjections().first).single;
    expect(edited.name, 'At 50 · 7%');
    expect(edited.monthly, 0);

    await repository.deleteProjection(saved.id!);
    expect(await repository.watchProjections().first, isEmpty);
  });

  test('a purchase without its price stores only what was typed', () {
    final purchase = Purchase(
      uuid: '1b4e28ba-2fa1-41d2-883f-0016d3cca427',
      stockId: 1,
      date: LocalDate.parse('2026-11-25'),
      amount: 530.92,
      shares: 4.19981805,
    );

    expect(purchase.toJson(), {
      'uuid': '1b4e28ba-2fa1-41d2-883f-0016d3cca427',
      'stockId': 1,
      'date': '2026-11-25',
      'amount': 530.92,
      'shares': 4.19981805,
    });
    expect(purchase.price, closeTo(126.415000288, 1e-8));
  });
}
