import '../../../backup/backup_file.dart';
import '../../../core/local_date.dart';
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

/// The Stocks part of a backup file (`stocks`). Stocks are named by their
/// symbol, which is the same on every device; purchases, charts and
/// projections carry their uuids.
class StocksBackup {
  const StocksBackup({
    required this.stocks,
    required this.purchases,
    required this.charts,
    required this.projections,
  });

  /// What [data] holds, for an export.
  factory StocksBackup.of(StocksData data) {
    final symbolOf = {for (final stock in data.stocks) stock.id: stock.symbol};
    final screens = [
      const ChartScope.overview(),
      for (final stock in data.stocks) ChartScope.stock(stock.id!),
    ];
    return StocksBackup(
      stocks: data.stocks,
      purchases: [
        for (final purchase in data.purchases)
          if (symbolOf[purchase.stockId] case final symbol?)
            BackupPurchase(
              uuid: purchase.uuid,
              symbol: symbol,
              date: purchase.date,
              amount: purchase.amount,
              shares: purchase.shares,
            ),
      ],
      charts: [
        for (final scope in screens)
          for (final chart in data.charts[scope] ?? const <ChartSpec>[])
            BackupChart(
              symbol: scope.isOverview ? null : symbolOf[scope.stockId],
              chart: chart,
            ),
      ],
      projections: [
        for (final projection in data.projections)
          if (projection.stockId == null ||
              symbolOf.containsKey(projection.stockId))
            BackupProjection(
              symbol: symbolOf[projection.stockId],
              projection: projection,
            ),
      ],
    );
  }

  /// Reads the part from a backup file. Throws [BackupException] when it
  /// isn't what a backup holds. A uuid (or a symbol) that comes twice is
  /// taken once.
  factory StocksBackup.fromJson(Object? json) {
    final part = _map(json);
    final stocks = <String, Stock>{};
    for (final item in _list(part, 'stocks')) {
      final stock = _map(item);
      final symbol = _string(stock, 'symbol');
      stocks.putIfAbsent(
        symbol,
        () => Stock(
          symbol: symbol,
          name: _text(stock, 'name'),
          exchange: _text(stock, 'exchange'),
          currency: _string(stock, 'currency'),
        ),
      );
    }
    String? symbolIn(Map<String, Object?> item) {
      final symbol = _optionalString(item, 'stock');
      if (symbol != null && !stocks.containsKey(symbol)) _damaged();
      return symbol;
    }

    final purchases = <String, BackupPurchase>{};
    for (final element in _list(part, 'purchases')) {
      final item = _map(element);
      final uuid = _string(item, 'uuid');
      purchases.putIfAbsent(
        uuid,
        () => BackupPurchase(
          uuid: uuid,
          symbol: symbolIn(item) ?? _damaged(),
          date: _date(item, 'date'),
          amount: _positive(item, 'amount'),
          shares: _positive(item, 'shares'),
        ),
      );
    }
    final charts = <String, BackupChart>{};
    for (final element in _list(part, 'charts')) {
      final item = _map(element);
      final uuid = _string(item, 'uuid');
      charts.putIfAbsent(
        uuid,
        () => BackupChart(
          symbol: symbolIn(item),
          chart: ChartSpec(
            _named(ChartKind.values, item['kind']),
            uuid: uuid,
            period: _named(ChartPeriod.values, item['period']),
          ),
        ),
      );
    }
    final projections = <String, BackupProjection>{};
    for (final element in _list(part, 'projections')) {
      final item = _map(element);
      final uuid = _string(item, 'uuid');
      projections.putIfAbsent(
        uuid,
        () => BackupProjection(
          symbol: symbolIn(item),
          projection: Projection(
            uuid: uuid,
            name: _text(item, 'name'),
            targetDate: _date(item, 'targetDate'),
            method: _named(GrowthMethod.values, item['method']),
            fixedRate: switch (item['fixedRate']) {
              null => null,
              final num rate when rate.isFinite => rate.toDouble(),
              _ => _damaged(),
            },
            monthly: switch (item['monthly']) {
              null => 0,
              final num monthly when monthly.isFinite && monthly >= 0 =>
                monthly.toDouble(),
              _ => _damaged(),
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

  /// A file without a Stocks part.
  static const empty = StocksBackup(
    stocks: [],
    purchases: [],
    charts: [],
    projections: [],
  );

  /// Without ids, which belong to a device.
  final List<Stock> stocks;
  final List<BackupPurchase> purchases;

  /// The overview's charts first, then each stock's, each screen in order.
  final List<BackupChart> charts;
  final List<BackupProjection> projections;

  Map<String, Object?> toJson() => {
    'stocks': [
      for (final stock in stocks)
        {
          'symbol': stock.symbol,
          'name': stock.name,
          'exchange': stock.exchange,
          'currency': stock.currency,
        },
    ],
    'purchases': [
      for (final purchase in purchases)
        {
          'uuid': purchase.uuid,
          'stock': purchase.symbol,
          'date': purchase.date.toString(),
          'amount': purchase.amount,
          'shares': purchase.shares,
        },
    ],
    'charts': [
      for (final item in charts)
        {
          'uuid': item.chart.uuid,
          'stock': item.symbol,
          'kind': item.chart.kind.name,
          'period': item.chart.period.name,
        },
    ],
    'projections': [
      for (final item in projections)
        {
          'uuid': item.projection.uuid,
          'name': item.projection.name,
          'stock': item.symbol,
          'targetDate': item.projection.targetDate.toString(),
          'method': item.projection.method.name,
          'fixedRate': item.projection.fixedRate,
          'monthly': item.projection.monthly,
        },
    ],
  };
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

Never _damaged() => throw const BackupException.damaged();

Map<String, Object?> _map(Object? json) =>
    json is Map<String, Object?> ? json : _damaged();

List<Object?> _list(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      null => const [],
      final List<Object?> list => list,
      _ => _damaged(),
    };

/// A string that isn't empty.
String _string(Map<String, Object?> json, String key) => switch (json[key]) {
  final String text when text.isNotEmpty => text,
  _ => _damaged(),
};

/// A string that may be empty.
String _text(Map<String, Object?> json, String key) => switch (json[key]) {
  final String text => text,
  _ => _damaged(),
};

String? _optionalString(Map<String, Object?> json, String key) =>
    json[key] == null ? null : _string(json, key);

double _positive(Map<String, Object?> json, String key) => switch (json[key]) {
  final num value when value.isFinite && value > 0 => value.toDouble(),
  _ => _damaged(),
};

LocalDate _date(Map<String, Object?> json, String key) {
  try {
    return LocalDate.parse(_string(json, key));
  } on FormatException {
    _damaged();
  }
}

T _named<T extends Enum>(List<T> values, Object? name) =>
    values.asNameMap()[name] ?? _damaged();
