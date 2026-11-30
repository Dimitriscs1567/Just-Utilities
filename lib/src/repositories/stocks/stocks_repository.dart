import '../../models/stocks/chart_spec.dart';
import '../../models/stocks/projection.dart';
import '../../models/stocks/purchase.dart';
import '../../models/stocks/stock.dart';
import '../../models/stocks/stocks_backup.dart';
import '../../services/database/app_database.dart';

/// The user's own Stocks data: stocks, purchases, each screen's charts and
/// the projections. Every record is read and written through its model's
/// `fromJson` / `toJson`.
class StocksRepository {
  StocksRepository(this._db);

  final AppDatabase _db;

  static const _stocks = Collection<int>('stocks');
  static const _purchases = Collection<int>('purchases');
  static const _charts = Collection<String>('charts');
  static const _projections = Collection<int>('projections');

  static const _byKey = DataQuery(sortBy: [DataQuery.key]);
  static const _purchaseOrder = DataQuery(sortBy: ['date', DataQuery.key]);

  /// Deletes everything the user made: stocks, purchases, charts and
  /// projections.
  Future<void> deleteAll() => _db.transaction((session) async {
    await session.deleteWhere(_stocks);
    await session.deleteWhere(_purchases);
    await session.deleteWhere(_charts);
    await session.deleteWhere(_projections);
  });

  /// Everything at one moment: what a backup holds.
  Future<StocksData> data() => _db.transaction((session) async {
    final (stocks, purchases, charts, projections) = await (
      session.find(_stocks, _byKey),
      session.find(_purchases, _purchaseOrder),
      session.find(_charts),
      session.find(_projections, _byKey),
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
  Future<ImportedStocks> importBackup(StocksImport plan) => _db.transaction((
    session,
  ) async {
    final idOf = {
      for (final r in await session.find(_stocks))
        Stock.fromJson(r.key, r.value).symbol: r.key,
    };
    final chartLists = {
      for (final r in await session.find(_charts))
        r.key: ChartSpec.listFromJson(r.value),
    };
    final changedLists = <String>{};

    var stocks = 0;
    for (final stock in plan.newStocks) {
      if (idOf.containsKey(stock.symbol)) continue;
      final id = await session.add(_stocks, stock.toJson());
      idOf[stock.symbol] = id;
      // Its screen gets the backup's charts for it, if any.
      final key = ChartScope.stock(id).key;
      chartLists[key] = [];
      changedLists.add(key);
      stocks++;
    }

    final purchaseIds = {
      for (final r in await session.find(_purchases))
        Purchase.fromJson(r.key, r.value).uuid,
    };
    var purchases = 0;
    for (final item in plan.newPurchases) {
      final stockId = idOf[item.symbol];
      if (stockId == null || !purchaseIds.add(item.uuid)) continue;
      await session.add(_purchases, item.toPurchase(stockId).toJson());
      purchases++;
    }

    final projectionIds = {
      for (final r in await session.find(_projections))
        Projection.fromJson(r.key, r.value).uuid,
    };
    var projections = 0;
    for (final item in plan.newProjections) {
      final symbol = item.symbol;
      final stockId = symbol == null ? null : idOf[symbol];
      if (symbol != null && stockId == null) continue;
      if (!projectionIds.add(item.projection.uuid)) continue;
      await session.add(_projections, item.toProjection(stockId).toJson());
      projections++;
    }

    final chartIds = {
      for (final charts in chartLists.values)
        for (final chart in charts) chart.uuid,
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
      if (list.any((chart) => chart.kind == item.chart.kind) ||
          !chartIds.add(item.chart.uuid)) {
        continue;
      }
      list.add(item.chart);
      changedLists.add(key);
      charts++;
    }
    for (final key in changedLists) {
      await session.put(_charts, key, ChartSpec.listToJson(chartLists[key]!));
    }
    return (
      stocks: stocks,
      purchases: purchases,
      projections: projections,
      charts: charts,
    );
  });

  /// Stocks in the order they were added.
  Stream<List<Stock>> watchStocks() => _db
      .watch(_stocks, _byKey)
      .map(
        (records) => [for (final r in records) Stock.fromJson(r.key, r.value)],
      );

  Future<List<Stock>> stocks() async => [
    for (final r in await _db.find(_stocks, _byKey))
      Stock.fromJson(r.key, r.value),
  ];

  Future<Stock?> stock(int id) async {
    final json = await _db.get(_stocks, id);
    return json == null ? null : Stock.fromJson(id, json);
  }

  Future<Stock?> stockWithSymbol(String symbol) async {
    final records = await _db.find(
      _stocks,
      DataQuery(where: ('symbol', symbol), sortBy: const [DataQuery.key]),
    );
    final record = records.firstOrNull;
    return record == null ? null : Stock.fromJson(record.key, record.value);
  }

  /// Saves a new stock (its page has no charts yet) and returns it with its
  /// id.
  Future<Stock> addStock(Stock stock) async {
    final id = await _db.add(_stocks, stock.toJson());
    return stock.copyWith(id: id);
  }

  Future<void> updateStock(Stock stock) =>
      _db.put(_stocks, stock.id!, stock.toJson());

  /// Deletes the stock with its purchases, charts and projections. The
  /// database can give a deleted id to the next new record, so nothing may
  /// be left under it.
  Future<void> deleteStock(int id) => _db.transaction((session) async {
    final ofStock = DataQuery(where: ('stockId', id));
    await session.deleteWhere(_purchases, ofStock);
    await session.deleteWhere(_projections, ofStock);
    await session.delete(_charts, ChartScope.stock(id).key);
    await session.delete(_stocks, id);
  });

  /// Every purchase, by date.
  Stream<List<Purchase>> watchPurchases() => _db
      .watch(_purchases, _purchaseOrder)
      .map(
        (records) => [
          for (final r in records) Purchase.fromJson(r.key, r.value),
        ],
      );

  Future<List<Purchase>> purchases() async => [
    for (final r in await _db.find(_purchases, _purchaseOrder))
      Purchase.fromJson(r.key, r.value),
  ];

  /// Saves a new purchase and returns it with its id.
  Future<Purchase> addPurchase(Purchase purchase) async {
    final id = await _db.add(_purchases, purchase.toJson());
    return purchase.copyWith(id: id);
  }

  Future<void> updatePurchase(Purchase purchase) =>
      _db.put(_purchases, purchase.id!, purchase.toJson());

  Future<void> deletePurchase(int id) => _db.delete(_purchases, id);

  /// The charts on [scope]'s screen, in order; none until the user adds
  /// some.
  Stream<List<ChartSpec>> watchCharts(ChartScope scope) => _db
      .watchRecord(_charts, scope.key)
      .map((json) => json == null ? const [] : ChartSpec.listFromJson(json));

  /// Every screen's charts.
  Stream<Map<ChartScope, List<ChartSpec>>> watchAllCharts() =>
      _db.watch(_charts).map(_chartsByScope);

  Future<void> saveCharts(ChartScope scope, List<ChartSpec> charts) =>
      _db.put(_charts, scope.key, ChartSpec.listToJson(charts));

  static Map<ChartScope, List<ChartSpec>> _chartsByScope(
    List<DataRecord<String>> records,
  ) => {
    for (final r in records)
      ?ChartScope.fromKey(r.key): ChartSpec.listFromJson(r.value),
  };

  /// Every projection, in the order they were added.
  Stream<List<Projection>> watchProjections() => _db
      .watch(_projections, _byKey)
      .map(
        (records) => [
          for (final r in records) Projection.fromJson(r.key, r.value),
        ],
      );

  /// Saves a new projection (returned with its id) or an edited one.
  Future<Projection> saveProjection(Projection projection) async {
    final id = projection.id;
    if (id != null) {
      await _db.put(_projections, id, projection.toJson());
      return projection;
    }
    final newId = await _db.add(_projections, projection.toJson());
    return Projection.fromJson(newId, projection.toJson());
  }

  Future<void> deleteProjection(int id) => _db.delete(_projections, id);
}
