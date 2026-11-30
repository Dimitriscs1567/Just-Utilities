import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/backup_file.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/stocks/chart_spec.dart';
import 'package:just_utilities/src/models/stocks/projection.dart';
import 'package:just_utilities/src/models/stocks/purchase.dart';
import 'package:just_utilities/src/models/stocks/stocks_backup.dart';
import 'package:just_utilities/src/repositories/stocks/stocks_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';
import 'package:just_utilities/src/services/migrations/migrations.dart';
import 'package:just_utilities/src/utils/ids.dart';

import '../support/sheet_data.dart';
import '../support/stocks_seed.dart';

final aapl = vuaa.copyWith(
  symbol: 'AAPL',
  exchange: 'NasdaqGS',
  currency: 'USD',
);
final target = LocalDate.parse('2040-09-01');

/// A device's own in-memory database.
Future<AppDatabase> openDevice() async {
  final db = await MemoryDatabases().open('device.db');
  addTearDown(db.close);
  return db;
}

/// A device ([db], or a new one), with value vs invested and yearly
/// earnings on its overview.
Future<StocksRepository> device([AppDatabase? db]) async {
  final repository = StocksRepository(db ?? await openDevice());
  await repository.saveCharts(const ChartScope.overview(), [
    newChart(ChartKind.valueVsInvested),
    newChart(ChartKind.yearlyEarnings),
  ]);
  return repository;
}

/// The phone: a [device] with VUAA, the sheet's purchases, profit per buy
/// on VUAA's page, a projection of VUAA and one of the overall.
Future<StocksRepository> phone([AppDatabase? db]) async {
  final phone = await device(db);
  final stock = await phone.addStock(vuaa);
  await phone.saveCharts(ChartScope.stock(stock.id!), [
    newChart(ChartKind.profitPerBuy),
  ]);
  for (final purchase in sheetPurchases(stock.id!)) {
    await phone.addPurchase(purchase);
  }
  await phone.saveProjection(
    Projection(
      uuid: newUuid(),
      name: 'VUAA at 50',
      stockId: stock.id,
      targetDate: target,
      method: GrowthMethod.holdingTime,
    ),
  );
  await phone.saveProjection(
    Projection(
      uuid: newUuid(),
      name: 'Projected 50 · 8%',
      targetDate: target,
      method: GrowthMethod.fixedRate,
      fixedRate: 0.08,
      monthly: 500,
    ),
  );
  return phone;
}

/// [stores] through JSON, as in a file.
Map<String, List<BackupRecord>> throughJson(
  Map<String, List<BackupRecord>> stores,
) => BackupFile.fromJson(
  jsonDecode(
    jsonEncode(
      BackupFile(
        exportedAt: null,
        stores: stores,
      ).toJson(version: schemaVersion),
    ),
  ) as Map<String, Object?>,
).stores;

/// What [from]'s backup holds for Stocks, read back as an import reads it.
Future<StocksBackup> backupOf(StocksRepository from) async =>
    StocksBackup.fromStores(
      throughJson(StocksBackup.storesOf(await from.data())),
    );

Future<StocksImport> plan(StocksRepository from, StocksRepository into) async =>
    StocksImport.plan(await backupOf(from), await into.data());

List<ChartKind> kinds(List<ChartSpec>? charts) => [
  for (final chart in charts ?? const <ChartSpec>[]) chart.kind,
];

void main() {
  test('an export holds the Stocks stores record for record, as the '
      'database keeps them', () async {
    final db = await openDevice();
    final stores = StocksBackup.storesOf(await (await phone(db)).data());

    for (final name in [
      StocksBackup.stocksStore,
      StocksBackup.purchasesStore,
      StocksBackup.chartsStore,
      StocksBackup.projectionsStore,
    ]) {
      expect(
        {for (final record in stores[name]!) record.key: record.value},
        {
          for (final record in await db.find(Collection<Object>(name)))
            record.key: record.value,
        },
        reason: name,
      );
    }
    expect(stores[StocksBackup.purchasesStore], hasLength(18));
    expect(stores[StocksBackup.purchasesStore]!.first.value, {
      'uuid': sheetUuid(1, 0),
      'stockId': 1,
      'date': '2025-06-30',
      'amount': 100.0,
      'shares': 0.98775187,
    });
    expect(
      [for (final r in stores[StocksBackup.chartsStore]!) r.key],
      ['overview', 'stock:1'],
    );
  });

  test('an import reads stocks by symbol, and every uuid', () async {
    final backup = await backupOf(await phone());

    expect([for (final s in backup.stocks) s.symbol], ['VUAA.DE']);
    expect(backup.purchases, hasLength(18));
    expect(backup.purchases.first.symbol, 'VUAA.DE');
    expect(backup.purchases.first.uuid, sheetUuid(1, 0));
    expect(
      [for (final c in backup.charts) (c.symbol, c.chart.kind)],
      [
        (null, ChartKind.valueVsInvested),
        (null, ChartKind.yearlyEarnings),
        ('VUAA.DE', ChartKind.profitPerBuy),
      ],
    );
    expect(backup.charts.map((c) => c.chart.uuid).toSet(), hasLength(3));
    expect([for (final p in backup.projections) p.symbol], ['VUAA.DE', null]);
    expect(backup.projections.last.projection.fixedRate, 0.08);
    expect(backup.projections.last.projection.monthly, 500);
  });

  test('an import into another device adds everything with its own ids, and '
      'a second one adds nothing', () async {
    final from = await phone();
    final into = await device();
    await into.addStock(aapl);

    final first = await plan(from, into);
    expect([for (final s in first.newStocks) s.symbol], ['VUAA.DE']);
    expect(first.newPurchases, hasLength(18));
    expect(first.newProjections, hasLength(2));
    // VUAA's page is new, so it gets the phone's chart; the overview
    // already shows both kinds the phone's has.
    expect([for (final c in first.newCharts) c.symbol], ['VUAA.DE']);
    expect(kinds([for (final c in first.chartsLeftOut) c.chart]), [
      ChartKind.valueVsInvested,
      ChartKind.yearlyEarnings,
    ]);
    expect(await into.importBackup(first), (
      stocks: 1,
      purchases: 18,
      projections: 2,
      charts: 1,
    ));

    final data = await into.data();
    final vuaaHere = data.stocks.singleWhere((s) => s.symbol == 'VUAA.DE');
    expect(vuaaHere.id, 2);
    expect(data.purchases.map((p) => p.stockId).toSet(), {2});
    expect(data.purchases.map((p) => p.uuid).toList(), [
      for (var i = 0; i < 18; i++) sheetUuid(1, i),
    ]);
    expect([for (final p in data.projections) p.stockId], [2, null]);
    expect(
      data.charts[const ChartScope.stock(2)]!.single.uuid,
      first.newCharts.single.chart.uuid,
    );
    expect(kinds(data.charts[const ChartScope.overview()]), [
      ChartKind.valueVsInvested,
      ChartKind.yearlyEarnings,
    ]);

    final second = await plan(from, into);
    expect(second.isEmpty, isTrue);
    expect([for (final s in second.stocksHere) s.id], [2]);
    expect(second.purchasesHere, 18);
    expect(second.projectionsHere, 2);
    expect(second.chartsHere, 1);
    expect(await into.importBackup(first), (
      stocks: 0,
      purchases: 0,
      projections: 0,
      charts: 0,
    ));
  });

  test('an import changes and removes nothing here, and brings back what '
      'was deleted here', () async {
    final from = await phone();
    final into = await device();
    await into.importBackup(await plan(from, into));
    final purchases = await into.purchases();
    await into.updatePurchase(purchases[0].copyWith(amount: 101));
    await into.deletePurchase(purchases[1].id!);
    final own = await into.addPurchase(
      Purchase(
        uuid: newUuid(),
        stockId: purchases[0].stockId,
        date: LocalDate.parse('2026-11-27'),
        amount: 250,
        shares: 1.95,
      ),
    );

    final again = await plan(from, into);
    expect([for (final p in again.newPurchases) p.uuid], [purchases[1].uuid]);
    expect(again.purchasesHere, 17);
    await into.importBackup(again);

    final after = await into.purchases();
    expect(after, hasLength(19));
    expect(after.firstWhere((p) => p.uuid == purchases[0].uuid).amount, 101);
    expect(after.map((p) => p.uuid), contains(purchases[1].uuid));
    expect(after.map((p) => p.uuid), contains(own.uuid));
  });

  test('a stock already here is matched by its symbol and gets the purchases '
      'it lacks', () async {
    final from = await phone();
    final into = await device();
    await into.addStock(aapl);
    final mine = await into.addStock(vuaa);
    await into.saveCharts(ChartScope.stock(mine.id!), [
      newChart(ChartKind.profitPerBuy),
    ]);
    await into.addPurchase(
      Purchase(
        uuid: newUuid(),
        stockId: mine.id!,
        date: LocalDate.parse('2026-11-27'),
        amount: 250,
        shares: 1.95,
      ),
    );

    final import = await plan(from, into);
    expect(import.newStocks, isEmpty);
    expect([for (final s in import.stocksHere) s.id], [mine.id]);
    // Its page already shows profit per buy.
    expect(import.newCharts, isEmpty);
    expect(import.chartsLeftOut, hasLength(3));
    await into.importBackup(import);

    final data = await into.data();
    expect(data.stocks, hasLength(2));
    expect(data.purchases, hasLength(19));
    expect(data.purchases.every((p) => p.stockId == mine.id), isTrue);
  });

  test('charts of a kind the screen lacks are added at its end', () async {
    final from = await phone();
    await from.saveCharts(const ChartScope.overview(), [
      newChart(ChartKind.valueVsInvested),
      newChart(ChartKind.allocation),
    ]);
    final into = await device();

    final import = await plan(from, into);
    expect(kinds([for (final c in import.newCharts) c.chart]), [
      ChartKind.allocation,
      ChartKind.profitPerBuy,
    ]);
    expect(kinds([for (final c in import.chartsLeftOut) c.chart]), [
      ChartKind.valueVsInvested,
    ]);
    await into.importBackup(import);

    expect(kinds((await into.data()).charts[const ChartScope.overview()]), [
      ChartKind.valueVsInvested,
      ChartKind.yearlyEarnings,
      ChartKind.allocation,
    ]);
  });

  test('damaged stores are refused, and missing ones are empty', () {
    Map<String, List<BackupRecord>> stores({
      Object stockKey = 1,
      Object? stockId = 1,
      Object? amount = 100,
      Object chartsKey = 'overview',
      Object? kind = 'allocation',
    }) => {
      StocksBackup.stocksStore: [
        BackupRecord(stockKey, const {
          'symbol': 'VUAA.DE',
          'name': 'Vanguard',
          'exchange': 'XETRA',
          'currency': 'EUR',
        }),
      ],
      StocksBackup.purchasesStore: [
        BackupRecord(1, {
          'uuid': 'p1',
          'stockId': stockId,
          'date': '2025-06-30',
          'amount': amount,
          'shares': 1,
        }),
      ],
      StocksBackup.chartsStore: [
        BackupRecord(chartsKey, {
          'charts': [
            {'uuid': 'c1', 'kind': kind, 'period': 'all'},
          ],
        }),
      ],
    };

    final read = StocksBackup.fromStores(stores());
    expect(read.purchases.single.symbol, 'VUAA.DE');
    expect(read.charts.single.symbol, isNull);
    expect(
      StocksBackup.fromStores(stores(chartsKey: 'stock:1'))
          .charts
          .single
          .symbol,
      'VUAA.DE',
    );
    for (final (name, damaged) in [
      ('a stock the file lacks', stores(stockId: 2)),
      ('no stock', stores(stockId: null)),
      ('a stock id that is not a number', stores(stockId: '1')),
      ('a stock keyed by a name', stores(stockKey: 'one')),
      ('nothing paid', stores(amount: 0)),
      ('an amount that is not a number', stores(amount: '100')),
      ('charts of a stock the file lacks', stores(chartsKey: 'stock:2')),
      ('charts of no screen', stores(chartsKey: 'nowhere')),
      ('an unknown kind', stores(kind: 'candles')),
    ]) {
      expect(
        () => StocksBackup.fromStores(damaged),
        throwsA(isA<BackupException>()),
        reason: name,
      );
    }
    final empty = StocksBackup.fromStores(const {});
    expect(empty.stocks, isEmpty);
    expect(empty.purchases, isEmpty);
  });
}
