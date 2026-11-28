import 'package:sembast/sembast.dart';

import '../../../core/ids.dart';
import '../domain/chart_spec.dart';
import '../domain/projection.dart';
import '../domain/purchase.dart';
import '../domain/stock.dart';
import '../domain/stocks_backup.dart';

/// The user's own Stocks data: stocks, purchases, each screen's charts and
/// the projections.
class StocksRepository {
  StocksRepository(this._db);

  final Database _db;

  static final _stocks = intMapStoreFactory.store('stocks');
  static final _purchases = intMapStoreFactory.store('purchases');
  static final _charts = stringMapStoreFactory.store('charts');
  static final _projections = intMapStoreFactory.store('projections');

  static final _stockOrder = Finder(sortOrders: [SortOrder(Field.key)]);
  static final _purchaseOrder = Finder(
    sortOrders: [SortOrder('date'), SortOrder(Field.key)],
  );
  static final _projectionOrder = Finder(sortOrders: [SortOrder(Field.key)]);

  /// Brings the stored data to the current format when the app opens. Data
  /// made during development, before uuids, gets them, and every screen
  /// (the overview and each stock) has its list of charts, so every chart
  /// has a uuid.
  Future<void> prepare() => _db.transaction((txn) async {
    for (final store in [_purchases, _projections]) {
      final keys = await store.findKeys(
        txn,
        finder: Finder(filter: Filter.isNull('uuid')),
      );
      for (final key in keys) {
        await store.record(key).update(txn, {'uuid': newUuid()});
      }
    }
    final scopes = [
      const ChartScope.overview(),
      for (final id in await _stocks.findKeys(txn)) ChartScope.stock(id),
    ];
    for (final scope in scopes) {
      final record = _charts.record(scope.key);
      final json = await record.get(txn);
      if (json == null) {
        await record.put(txn, _chartsJson(defaultCharts(scope)));
        continue;
      }
      final charts = [
        for (final chart in json['charts']! as List<Object?>)
          chart! as Map<String, Object?>,
      ];
      if (charts.every((chart) => chart['uuid'] != null)) continue;
      await record.put(txn, {
        'charts': [
          for (final chart in charts)
            {...chart, 'uuid': chart['uuid'] ?? newUuid()},
        ],
      });
    }
  });

  /// Everything at one moment: what a backup holds.
  Future<StocksData> data() => _db.transaction((txn) async {
    final (stocks, purchases, charts, projections) = await (
      _stocks.find(txn, finder: _stockOrder),
      _purchases.find(txn, finder: _purchaseOrder),
      _charts.find(txn),
      _projections.find(txn, finder: _projectionOrder),
    ).wait;
    return StocksData(
      stocks: [for (final r in stocks) Stock.fromJson(r.key, r.value)],
      purchases: [for (final r in purchases) Purchase.fromJson(r.key, r.value)],
      charts: _chartsByScope(charts),
      projections: [
        for (final r in projections) Projection.fromJson(r.key, r.value),
      ],
    );
  });

  /// Adds what [plan] adds, in one transaction, and says what it added.
  /// Anything that has appeared here since the plan was made is skipped, so
  /// importing twice adds nothing the second time.
  Future<ImportedStocks> importBackup(StocksImport plan) =>
      _db.transaction((txn) async {
        final idOf = {
          for (final r in await _stocks.find(txn))
            r.value['symbol']! as String: r.key,
        };
        final chartLists = {
          for (final r in await _charts.find(txn))
            r.key: [
              for (final chart in r.value['charts']! as List<Object?>)
                chart! as Map<String, Object?>,
            ],
        };
        final changedLists = <String>{};

        var stocks = 0;
        for (final stock in plan.newStocks) {
          if (idOf.containsKey(stock.symbol)) continue;
          final id = await _stocks.add(txn, stock.toJson());
          idOf[stock.symbol] = id;
          // Its screen gets the backup's charts for it, if any.
          final key = ChartScope.stock(id).key;
          chartLists[key] = [];
          changedLists.add(key);
          stocks++;
        }

        final purchaseIds = {
          for (final r in await _purchases.find(txn)) r.value['uuid'],
        };
        var purchases = 0;
        for (final item in plan.newPurchases) {
          final stockId = idOf[item.symbol];
          if (stockId == null || !purchaseIds.add(item.uuid)) continue;
          await _purchases.add(txn, item.toPurchase(stockId).toJson());
          purchases++;
        }

        final projectionIds = {
          for (final r in await _projections.find(txn)) r.value['uuid'],
        };
        var projections = 0;
        for (final item in plan.newProjections) {
          final symbol = item.symbol;
          final stockId = symbol == null ? null : idOf[symbol];
          if (symbol != null && stockId == null) continue;
          if (!projectionIds.add(item.projection.uuid)) continue;
          await _projections.add(txn, item.toProjection(stockId).toJson());
          projections++;
        }

        final chartIds = {
          for (final charts in chartLists.values)
            for (final chart in charts) chart['uuid'],
        };
        var charts = 0;
        for (final item in plan.newCharts) {
          final symbol = item.symbol;
          final stockId = symbol == null ? null : idOf[symbol];
          if (symbol != null && stockId == null) continue;
          final key = stockId == null
              ? const ChartScope.overview().key
              : ChartScope.stock(stockId).key;
          final list = chartLists.putIfAbsent(key, () => []);
          final kind = item.chart.kind.name;
          if (list.any((chart) => chart['kind'] == kind) ||
              !chartIds.add(item.chart.uuid)) {
            continue;
          }
          list.add(item.chart.toJson());
          changedLists.add(key);
          charts++;
        }
        for (final key in changedLists) {
          await _charts.record(key).put(txn, {'charts': chartLists[key]});
        }
        return (
          stocks: stocks,
          purchases: purchases,
          projections: projections,
          charts: charts,
        );
      });

  /// Stocks in the order they were added.
  Stream<List<Stock>> watchStocks() => _stocks
      .query(finder: _stockOrder)
      .onSnapshots(_db)
      .map(
        (records) => [for (final r in records) Stock.fromJson(r.key, r.value)],
      );

  Future<List<Stock>> stocks() async {
    final records = await _stocks.find(_db, finder: _stockOrder);
    return [for (final r in records) Stock.fromJson(r.key, r.value)];
  }

  Future<Stock?> stock(int id) async {
    final json = await _stocks.record(id).get(_db);
    return json == null ? null : Stock.fromJson(id, json);
  }

  Future<Stock?> stockWithSymbol(String symbol) async {
    final record = await _stocks.findFirst(
      _db,
      finder: Finder(filter: Filter.equals('symbol', symbol)),
    );
    return record == null ? null : Stock.fromJson(record.key, record.value);
  }

  /// Saves a new stock, with its page's default charts, and returns it with
  /// its id.
  Future<Stock> addStock(Stock stock) => _db.transaction((txn) async {
    final id = await _stocks.add(txn, stock.toJson());
    final scope = ChartScope.stock(id);
    await _charts.record(scope.key).put(txn, _chartsJson(defaultCharts(scope)));
    return stock.copyWith(id: id);
  });

  Future<void> updateStock(Stock stock) =>
      _stocks.record(stock.id!).put(_db, stock.toJson());

  /// Deletes the stock with its purchases, charts and projections. sembast
  /// can give a deleted id to the next new record, so nothing may be left
  /// under it.
  Future<void> deleteStock(int id) => _db.transaction((txn) async {
    final ofStock = Finder(filter: Filter.equals('stockId', id));
    await _purchases.delete(txn, finder: ofStock);
    await _projections.delete(txn, finder: ofStock);
    await _charts.record(ChartScope.stock(id).key).delete(txn);
    await _stocks.record(id).delete(txn);
  });

  /// Every purchase, by date.
  Stream<List<Purchase>> watchPurchases() => _purchases
      .query(finder: _purchaseOrder)
      .onSnapshots(_db)
      .map(
        (records) => [
          for (final r in records) Purchase.fromJson(r.key, r.value),
        ],
      );

  Future<List<Purchase>> purchases() async {
    final records = await _purchases.find(_db, finder: _purchaseOrder);
    return [for (final r in records) Purchase.fromJson(r.key, r.value)];
  }

  /// Saves a new purchase and returns it with its id.
  Future<Purchase> addPurchase(Purchase purchase) async {
    final id = await _purchases.add(_db, purchase.toJson());
    return purchase.copyWith(id: id);
  }

  Future<void> updatePurchase(Purchase purchase) =>
      _purchases.record(purchase.id!).put(_db, purchase.toJson());

  Future<void> deletePurchase(int id) => _purchases.record(id).delete(_db);

  /// The charts on [scope]'s screen, in order. A screen gets its default
  /// charts when it's made ([prepare], [addStock]); one without a list
  /// shows them too.
  Stream<List<ChartSpec>> watchCharts(ChartScope scope) => _charts
      .record(scope.key)
      .onSnapshot(_db)
      .map(
        (record) =>
            record == null ? defaultCharts(scope) : _specs(record.value),
      );

  /// Every screen's charts.
  Stream<Map<ChartScope, List<ChartSpec>>> watchAllCharts() =>
      _charts.query().onSnapshots(_db).map(_chartsByScope);

  Future<void> saveCharts(ChartScope scope, List<ChartSpec> charts) =>
      _charts.record(scope.key).put(_db, _chartsJson(charts));

  static Map<String, Object?> _chartsJson(List<ChartSpec> charts) => {
    'charts': [for (final chart in charts) chart.toJson()],
  };

  static List<ChartSpec> _specs(Map<String, Object?> json) => [
    for (final chart in json['charts']! as List<Object?>)
      ?ChartSpec.fromJson(chart! as Map<String, Object?>),
  ];

  static Map<ChartScope, List<ChartSpec>> _chartsByScope(
    List<RecordSnapshot<String, Map<String, Object?>>> records,
  ) => {for (final r in records) ?ChartScope.fromKey(r.key): _specs(r.value)};

  /// Every projection, in the order they were added.
  Stream<List<Projection>> watchProjections() => _projections
      .query(finder: _projectionOrder)
      .onSnapshots(_db)
      .map(
        (records) => [
          for (final r in records) Projection.fromJson(r.key, r.value),
        ],
      );

  /// Saves a new projection (returned with its id) or an edited one.
  Future<Projection> saveProjection(Projection projection) async {
    final id = projection.id;
    if (id != null) {
      await _projections.record(id).put(_db, projection.toJson());
      return projection;
    }
    final newId = await _projections.add(_db, projection.toJson());
    return Projection.fromJson(newId, projection.toJson());
  }

  Future<void> deleteProjection(int id) => _projections.record(id).delete(_db);
}
