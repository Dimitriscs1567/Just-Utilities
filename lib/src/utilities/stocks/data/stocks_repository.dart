import 'package:sembast/sembast.dart';

import '../domain/chart_spec.dart';
import '../domain/projection.dart';
import '../domain/purchase.dart';
import '../domain/stock.dart';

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

  /// Saves a new stock and returns it with its id.
  Future<Stock> addStock(Stock stock) async {
    final id = await _stocks.add(_db, stock.toJson());
    return stock.copyWith(id: id);
  }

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

  /// The charts on [scope]'s screen, in order; its defaults until the user
  /// changes them.
  Stream<List<ChartSpec>> watchCharts(ChartScope scope) => _charts
      .record(scope.key)
      .onSnapshot(_db)
      .map(
        (record) =>
            record == null ? defaultCharts(scope) : _specs(record.value),
      );

  Future<void> saveCharts(ChartScope scope, List<ChartSpec> charts) =>
      _charts.record(scope.key).put(_db, {
        'charts': [for (final chart in charts) chart.toJson()],
      });

  static List<ChartSpec> _specs(Map<String, Object?> json) => [
    for (final chart in json['charts']! as List<Object?>)
      ?ChartSpec.fromJson(chart! as Map<String, Object?>),
  ];

  /// Every projection, in the order they were added.
  Stream<List<Projection>> watchProjections() => _projections
      .query(finder: Finder(sortOrders: [SortOrder(Field.key)]))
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
