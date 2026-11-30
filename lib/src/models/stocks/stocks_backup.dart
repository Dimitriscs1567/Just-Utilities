import '../shared/backup_file.dart';
import '../shared/backup_json.dart';
import '../shared/chart_period.dart';
import '../shared/local_date.dart';
import 'chart_spec.dart';
import 'projection.dart';
import 'purchase.dart';
import 'stock.dart';

/// Everything the Stocks utility keeps for the user at one moment: what a
/// backup holds.
class StocksData {
  const StocksData({
    required this.stocks,
    required this.purchases,
    required this.charts,
    required this.projections,
  });

  /// In the order they were added.
  final List<Stock> stocks;

  /// By date.
  final List<Purchase> purchases;

  /// Each screen's charts, in order.
  final Map<ChartScope, List<ChartSpec>> charts;

  /// In the order they were added.
  final List<Projection> projections;
}

/// A purchase in a backup, whose stock is named by its symbol.
class BackupPurchase {
  const BackupPurchase({
    required this.uuid,
    required this.symbol,
    required this.date,
    required this.amount,
    required this.shares,
  });

  final String uuid;
  final String symbol;
  final LocalDate date;
  final double amount;
  final double shares;

  /// The purchase on this device, where its stock is [stockId].
  Purchase toPurchase(int stockId) => Purchase(
    uuid: uuid,
    stockId: stockId,
    date: date,
    amount: amount,
    shares: shares,
  );
}

/// A chart in a backup: on the overview ([symbol] null) or a stock's page.
class BackupChart {
  const BackupChart({required this.symbol, required this.chart});

  final String? symbol;
  final ChartSpec chart;
}

/// A projection in a backup: of the overall ([symbol] null) or a stock.
class BackupProjection {
  const BackupProjection({required this.symbol, required this.projection});

  final String? symbol;

  /// Without an id or a stock id, which belong to a device.
  final Projection projection;

  /// The projection on this device, where its stock is [stockId].
  Projection toProjection(int? stockId) => Projection(
    uuid: projection.uuid,
    name: projection.name,
    stockId: stockId,
    targetDate: projection.targetDate,
    method: projection.method,
    fixedRate: projection.fixedRate,
    monthly: projection.monthly,
  );
}

/// What a backup's Stocks stores hold, with each purchase, chart and
/// projection naming its stock by symbol (the same on every device)
/// instead of by the id it has on the device the backup came from.
class StocksBackup {
  const StocksBackup({
    required this.stocks,
    required this.purchases,
    required this.charts,
    required this.projections,
  });

  /// Reads the Stocks stores of a backup ([stores], in the current
  /// version): the database's records, whose stock ids are the ids of the
  /// file's own stocks. Throws [BackupException] when they aren't what the
  /// database keeps. A uuid (or a symbol) that comes twice is taken once.
  factory StocksBackup.fromStores(Map<String, List<BackupRecord>> stores) {
    final symbols = <int, String>{};
    final stocks = <String, Stock>{};
    for (final record in stores[stocksStore] ?? const <BackupRecord>[]) {
      final value = record.value;
      final symbol = readString(value, 'symbol');
      symbols[intKeyOf(record)] = symbol;
      stocks.putIfAbsent(
        symbol,
        () => Stock(
          symbol: symbol,
          name: readText(value, 'name'),
          exchange: readText(value, 'exchange'),
          currency: readString(value, 'currency'),
        ),
      );
    }
    String symbolOf(Object? stockId) => switch (stockId) {
      final int id => symbols[id] ?? damaged(),
      _ => damaged(),
    };

    final purchases = <String, BackupPurchase>{};
    for (final record in stores[purchasesStore] ?? const <BackupRecord>[]) {
      intKeyOf(record);
      final value = record.value;
      final uuid = readString(value, 'uuid');
      purchases.putIfAbsent(
        uuid,
        () => BackupPurchase(
          uuid: uuid,
          symbol: symbolOf(value['stockId']),
          date: readDate(value, 'date'),
          amount: readPositive(value, 'amount'),
          shares: readPositive(value, 'shares'),
        ),
      );
    }

    // A screen's record is keyed `overview` or `stock:<the stock's id>`.
    final screens = <ChartScope, Map<String, Object?>>{};
    for (final record in stores[chartsStore] ?? const <BackupRecord>[]) {
      final scope = switch (record.key) {
        final String key => ChartScope.fromKey(key),
        _ => null,
      };
      if (scope == null ||
          !(scope.isOverview || symbols.containsKey(scope.stockId))) {
        damaged();
      }
      screens[scope] = record.value;
    }
    final charts = <String, BackupChart>{};
    for (final scope in [
      const ChartScope.overview(),
      for (final id in [...symbols.keys]..sort()) ChartScope.stock(id),
    ]) {
      final screen = screens[scope];
      if (screen == null) continue;
      for (final element in readList(screen, 'charts')) {
        final item = readMap(element);
        final uuid = readString(item, 'uuid');
        charts.putIfAbsent(
          uuid,
          () => BackupChart(
            symbol: scope.isOverview ? null : symbols[scope.stockId],
            chart: ChartSpec(
              readNamed(ChartKind.values, item['kind']),
              uuid: uuid,
              period: readNamed(ChartPeriod.values, item['period']),
            ),
          ),
        );
      }
    }

    final projections = <String, BackupProjection>{};
    for (final record in stores[projectionsStore] ?? const <BackupRecord>[]) {
      intKeyOf(record);
      final value = record.value;
      final uuid = readString(value, 'uuid');
      projections.putIfAbsent(
        uuid,
        () => BackupProjection(
          symbol: switch (value['stockId']) {
            null => null,
            final stockId => symbolOf(stockId),
          },
          projection: Projection(
            uuid: uuid,
            name: readText(value, 'name'),
            targetDate: readDate(value, 'targetDate'),
            method: readNamed(GrowthMethod.values, value['method']),
            fixedRate: switch (value['fixedRate']) {
              null => null,
              final num rate when rate.isFinite => rate.toDouble(),
              _ => damaged(),
            },
            monthly: switch (value['monthly']) {
              null => 0,
              final num monthly when monthly.isFinite && monthly >= 0 =>
                monthly.toDouble(),
              _ => damaged(),
            },
          ),
        ),
      );
    }
    return StocksBackup(
      stocks: [...stocks.values],
      purchases: [...purchases.values],
      charts: [...charts.values],
      projections: [...projections.values],
    );
  }

  /// The database's stores that hold Stocks' data for the user, which a
  /// backup carries (the fetched prices aren't in it).
  static const stocksStore = 'stocks';
  static const purchasesStore = 'purchases';
  static const chartsStore = 'charts';
  static const projectionsStore = 'projections';

  /// [data]'s records in the Stocks stores, keyed and saved exactly as the
  /// database keeps them, for an export. Only what reads back: purchases
  /// and charts of the stocks that are there, projections of the overall or
  /// of such a stock.
  static Map<String, List<BackupRecord>> storesOf(StocksData data) {
    final ids = {for (final stock in data.stocks) stock.id};
    return {
      stocksStore: [
        for (final stock in data.stocks)
          BackupRecord(stock.id!, stock.toJson()),
      ],
      purchasesStore: [
        for (final purchase in data.purchases)
          if (ids.contains(purchase.stockId))
            BackupRecord(purchase.id!, purchase.toJson()),
      ],
      chartsStore: [
        for (final scope in [
          const ChartScope.overview(),
          for (final stock in data.stocks) ChartScope.stock(stock.id!),
        ])
          if (data.charts[scope] case final charts?)
            BackupRecord(scope.key, ChartSpec.listToJson(charts)),
      ],
      projectionsStore: [
        for (final projection in data.projections)
          if (projection.stockId == null || ids.contains(projection.stockId))
            BackupRecord(projection.id!, projection.toJson()),
      ],
    };
  }

  /// Without ids, which belong to a device.
  final List<Stock> stocks;
  final List<BackupPurchase> purchases;

  /// The overview's charts first, then each stock's, each screen in order.
  final List<BackupChart> charts;
  final List<BackupProjection> projections;
}

/// What importing a backup would add to this device and what it leaves.
/// Purchases, charts and projections are matched by uuid and stocks by
/// symbol; anything this device doesn't have is added, and nothing here is
/// removed or changed. A chart is left out when its screen already shows
/// that kind (each kind once per screen).
class StocksImport {
  const StocksImport({
    required this.newStocks,
    required this.stocksHere,
    required this.newPurchases,
    required this.purchasesHere,
    required this.newProjections,
    required this.projectionsHere,
    required this.newCharts,
    required this.chartsHere,
    required this.chartsLeftOut,
  });

  /// Works out what importing [backup] into [here] would do.
  factory StocksImport.plan(StocksBackup backup, StocksData here) {
    final bySymbol = {for (final stock in here.stocks) stock.symbol: stock};
    final purchaseIds = {for (final purchase in here.purchases) purchase.uuid};
    final projectionIds = {
      for (final projection in here.projections) projection.uuid,
    };
    final symbolOf = {for (final stock in here.stocks) stock.id: stock.symbol};
    final chartIds = <String>{};
    final kinds = <String?, Set<ChartKind>>{};
    for (final MapEntry(key: scope, value: charts) in here.charts.entries) {
      if (!scope.isOverview && !symbolOf.containsKey(scope.stockId)) continue;
      final symbol = symbolOf[scope.stockId];
      for (final chart in charts) {
        chartIds.add(chart.uuid);
        kinds.putIfAbsent(symbol, () => {}).add(chart.kind);
      }
    }

    final newCharts = <BackupChart>[];
    final chartsLeftOut = <BackupChart>[];
    var chartsHere = 0;
    for (final item in backup.charts) {
      if (chartIds.contains(item.chart.uuid)) {
        chartsHere++;
      } else if (kinds
          .putIfAbsent(item.symbol, () => {})
          .add(item.chart.kind)) {
        newCharts.add(item);
      } else {
        chartsLeftOut.add(item);
      }
    }
    final newPurchases = [
      for (final purchase in backup.purchases)
        if (!purchaseIds.contains(purchase.uuid)) purchase,
    ];
    final newProjections = [
      for (final item in backup.projections)
        if (!projectionIds.contains(item.projection.uuid)) item,
    ];
    return StocksImport(
      newStocks: [
        for (final stock in backup.stocks)
          if (!bySymbol.containsKey(stock.symbol)) stock,
      ],
      stocksHere: [for (final stock in backup.stocks) ?bySymbol[stock.symbol]],
      newPurchases: newPurchases,
      purchasesHere: backup.purchases.length - newPurchases.length,
      newProjections: newProjections,
      projectionsHere: backup.projections.length - newProjections.length,
      newCharts: newCharts,
      chartsHere: chartsHere,
      chartsLeftOut: chartsLeftOut,
    );
  }

  /// Stocks this device doesn't have (by symbol), to add.
  final List<Stock> newStocks;

  /// This device's stocks that the backup has too.
  final List<Stock> stocksHere;
  final List<BackupPurchase> newPurchases;
  final int purchasesHere;
  final List<BackupProjection> newProjections;
  final int projectionsHere;

  /// Charts to add at the end of their screens.
  final List<BackupChart> newCharts;
  final int chartsHere;

  /// Charts whose screen already shows their kind.
  final List<BackupChart> chartsLeftOut;

  /// Whether there's nothing to add.
  bool get isEmpty =>
      newStocks.isEmpty &&
      newPurchases.isEmpty &&
      newProjections.isEmpty &&
      newCharts.isEmpty;
}

/// What an import added.
typedef ImportedStocks = ({
  int stocks,
  int purchases,
  int projections,
  int charts,
});
