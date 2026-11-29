import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/backup/backup_file.dart';
import 'package:just_utilities/src/core/ids.dart';
import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/utilities/stocks/data/stocks_repository.dart';
import 'package:just_utilities/src/utilities/stocks/domain/chart_spec.dart';
import 'package:just_utilities/src/utilities/stocks/domain/projection.dart';
import 'package:just_utilities/src/utilities/stocks/domain/purchase.dart';
import 'package:just_utilities/src/utilities/stocks/domain/stocks_backup.dart';
import 'package:sembast/sembast.dart' hide Finder;
import 'package:sembast/sembast_memory.dart' show newDatabaseFactoryMemory;

import '../support/sheet_data.dart';
import '../support/stocks_seed.dart';

final aapl = vuaa.copyWith(
  symbol: 'AAPL',
  exchange: 'NasdaqGS',
  currency: 'USD',
);
final target = LocalDate.parse('2040-09-01');

/// A device: its own in-memory database, prepared as when the app opens,
/// with value vs invested and yearly earnings on its overview.
Future<StocksRepository> device() async {
  final db = await newDatabaseFactoryMemory().openDatabase('device.db');
  addTearDown(db.close);
  final repository = StocksRepository(db);
  await repository.prepare();
  await repository.saveCharts(const ChartScope.overview(), [
    newChart(ChartKind.valueVsInvested),
    newChart(ChartKind.yearlyEarnings),
  ]);
  return repository;
}

/// The phone: a [device] with VUAA, the sheet's purchases, profit per buy
/// on VUAA's page, a projection of VUAA and one of the overall.
Future<StocksRepository> phone() async {
  final phone = await device();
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

/// [from]'s backup part, through JSON as in a file.
Future<StocksBackup> backupOf(StocksRepository from) async =>
    StocksBackup.fromJson(
      jsonDecode(jsonEncode(StocksBackup.of(await from.data()).toJson())),
    );

Future<StocksImport> plan(StocksRepository from, StocksRepository into) async =>
    StocksImport.plan(await backupOf(from), await into.data());

List<ChartKind> kinds(List<ChartSpec>? charts) => [
  for (final chart in charts ?? const <ChartSpec>[]) chart.kind,
];

void main() {
  test('an export names stocks by symbol and keeps every uuid', () async {
    final data = await (await phone()).data();
    final json = StocksBackup.of(data).toJson();

    expect(json['stocks'], [
      {
        'symbol': 'VUAA.DE',
        'name': 'Vanguard S&P 500 UCITS ETF USD Accumulation',
        'exchange': 'XETRA',
        'currency': 'EUR',
      },
    ]);
    final purchases = json['purchases']! as List<Object?>;
    expect(purchases, hasLength(18));
    expect(purchases.first, {
      'uuid': sheetUuid(1, 0),
      'stock': 'VUAA.DE',
      'date': '2025-06-30',
      'amount': 100.0,
      'shares': 0.98775187,
    });
    final charts = [
      for (final chart in json['charts']! as List<Object?>)
        chart! as Map<String, Object?>,
    ];
    expect(
      [for (final c in charts) (c['stock'], c['kind'])],
      [
        (null, 'valueVsInvested'),
        (null, 'yearlyEarnings'),
        ('VUAA.DE', 'profitPerBuy'),
      ],
    );
    expect(charts.map((c) => c['uuid']).toSet(), hasLength(3));
    final projections = [
      for (final p in json['projections']! as List<Object?>)
        p! as Map<String, Object?>,
    ];
    expect([for (final p in projections) p['stock']], ['VUAA.DE', null]);
    expect(projections.last, containsPair('fixedRate', 0.08));

    expect(StocksBackup.fromJson(json).toJson(), json);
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

  test('a damaged part is refused, and missing lists are empty', () {
    Map<String, Object?> part({
      Object? stock = 'VUAA.DE',
      Object? amount = 100,
      Object? kind = 'allocation',
    }) => {
      'stocks': [
        {
          'symbol': 'VUAA.DE',
          'name': 'Vanguard',
          'exchange': 'XETRA',
          'currency': 'EUR',
        },
      ],
      'purchases': [
        {
          'uuid': 'p1',
          'stock': stock,
          'date': '2025-06-30',
          'amount': amount,
          'shares': 1,
        },
      ],
      'charts': [
        {'uuid': 'c1', 'stock': null, 'kind': kind, 'period': 'all'},
      ],
    };

    expect(StocksBackup.fromJson(part()).purchases, hasLength(1));
    for (final damaged in [
      part(stock: 'NVDA'),
      part(stock: null),
      part(amount: 0),
      part(amount: '100'),
      part(kind: 'candles'),
      {'stocks': 'VUAA.DE'},
      'stocks',
    ]) {
      expect(
        () => StocksBackup.fromJson(damaged),
        throwsA(isA<BackupException>()),
        reason: '$damaged',
      );
    }
    final empty = StocksBackup.fromJson(<String, Object?>{});
    expect(empty.stocks, isEmpty);
    expect(empty.purchases, isEmpty);
  });

  test('prepare gives data from before uuids its uuids, and makes no '
      'charts', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('old.db');
    addTearDown(db.close);
    await _oldFormat(db);
    final repository = StocksRepository(db);

    await repository.prepare();
    final data = await repository.data();
    expect(data.purchases.single.uuid, isNotEmpty);
    expect(data.projections.single.uuid, isNotEmpty);
    expect(kinds(data.charts[const ChartScope.overview()]), [
      ChartKind.allocation,
    ]);
    expect(data.charts[const ChartScope.stock(1)], isNull);
    final uuids = {
      data.purchases.single.uuid,
      data.projections.single.uuid,
      for (final charts in data.charts.values)
        for (final chart in charts) chart.uuid,
    };
    expect(uuids, hasLength(3));

    await repository.prepare();
    final again = await repository.data();
    expect({
      again.purchases.single.uuid,
      again.projections.single.uuid,
      for (final charts in again.charts.values)
        for (final chart in charts) chart.uuid,
    }, uuids);
  });
}

/// A stock, a purchase, a projection and the overview's charts as they
/// were stored before uuids, without VUAA's chart list.
Future<void> _oldFormat(Database db) async {
  await intMapStoreFactory.store('stocks').record(1).put(db, vuaa.toJson());
  await intMapStoreFactory.store('purchases').add(db, {
    'stockId': 1,
    'date': '2025-06-30',
    'amount': 100,
    'shares': 0.98775187,
  });
  await intMapStoreFactory.store('projections').add(db, {
    'name': 'Projected 50',
    'stockId': null,
    'targetDate': '2040-09-01',
    'method': 'totalReturn',
    'fixedRate': null,
    'monthly': 0,
  });
  await stringMapStoreFactory.store('charts').record('overview').put(db, {
    'charts': [
      {'kind': 'allocation', 'period': 'all'},
    ],
  });
}
