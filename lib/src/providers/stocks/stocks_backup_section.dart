import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shared/backup_file.dart';
import '../../models/stocks/stocks_backup.dart';
import '../../services/backup/backup_section.dart';
import '../../utils/formatting.dart';
import '../shared/formats_providers.dart';
import 'price_refresh.dart';
import 'stocks_providers.dart';

/// The Stocks part of the backup: the stores of stocks, purchases, charts
/// and projections.
class StocksBackupSection implements BackupSection {
  StocksBackupSection(this._ref);

  final Ref _ref;

  @override
  String get key => 'stocks';

  @override
  Future<Map<String, List<BackupRecord>>> export() async =>
      StocksBackup.storesOf(await _ref.read(stocksRepositoryProvider).data());

  @override
  Future<SectionImport> plan(Map<String, List<BackupRecord>> stores) async {
    final backup = StocksBackup.fromStores(stores);
    final here = await _ref.read(stocksRepositoryProvider).data();
    return _StocksSectionImport(_ref, backup, StocksImport.plan(backup, here));
  }
}

class _StocksSectionImport implements SectionImport {
  _StocksSectionImport(this._ref, StocksBackup backup, this._plan)
    : _tickers = {
        for (final stock in backup.stocks) stock.symbol: stock.ticker,
      };

  final Ref _ref;
  final StocksImport _plan;
  final Map<String, String> _tickers;

  Formats get _formats => _ref.read(formatsProvider);

  /// The overview, or a stock's page by its symbol.
  String _screen(String? symbol) =>
      symbol == null ? 'the overview' : "${_tickers[symbol]}'s page";

  @override
  bool get isEmpty => _plan.isEmpty;

  @override
  List<String> get adds {
    final formats = _formats;
    final plan = _plan;
    return [
      if (plan.newStocks.isNotEmpty)
        _named(formats.count(plan.newStocks.length, 'stock', 'stocks'), [
          for (final stock in plan.newStocks) stock.ticker,
        ]),
      if (plan.newPurchases.isNotEmpty) _purchases(plan.newPurchases),
      if (plan.newProjections.isNotEmpty)
        _named(
          formats.count(
            plan.newProjections.length,
            'projection',
            'projections',
          ),
          [for (final item in plan.newProjections) item.projection.name],
        ),
      if (plan.newCharts.isNotEmpty)
        _named(formats.count(plan.newCharts.length, 'chart', 'charts'), [
          for (final item in plan.newCharts)
            '${item.chart.kind.title} on ${_screen(item.symbol)}',
        ]),
    ];
  }

  /// "2 charts: Allocation on the overview, Profit per buy on VUAA's page";
  /// more than three are only counted.
  static String _named(String count, List<String> names) =>
      names.length > 3 ? count : '$count: ${names.join(', ')}';

  /// "2 purchases of VUAA", or "5 purchases: VUAA 2, NVDA 3".
  String _purchases(List<BackupPurchase> purchases) {
    final bySymbol = <String, int>{};
    for (final purchase in purchases) {
      bySymbol.update(purchase.symbol, (n) => n + 1, ifAbsent: () => 1);
    }
    final count = _formats.count(purchases.length, 'purchase', 'purchases');
    if (bySymbol.length == 1) {
      return '$count of ${_tickers[bySymbol.keys.single]}';
    }
    final perStock = [
      for (final MapEntry(key: symbol, value: n) in bySymbol.entries)
        '${_tickers[symbol]} ${_formats.whole(n)}',
    ];
    return '$count: ${perStock.join(', ')}';
  }

  @override
  List<String> get alreadyHere {
    final formats = _formats;
    final plan = _plan;
    return [
      if (plan.stocksHere.length > 3)
        formats.count(plan.stocksHere.length, 'stock', 'stocks')
      else
        for (final stock in plan.stocksHere) stock.ticker,
      if (plan.purchasesHere > 0)
        formats.count(plan.purchasesHere, 'purchase', 'purchases'),
      if (plan.projectionsHere > 0)
        formats.count(plan.projectionsHere, 'projection', 'projections'),
      if (plan.chartsHere > 0)
        formats.count(plan.chartsHere, 'chart', 'charts'),
    ];
  }

  @override
  List<String> get leftOut => switch (_plan.chartsLeftOut) {
    final all when all.length <= 3 => [
      for (final item in all)
        '${item.chart.kind.title}, which ${_screen(item.symbol)} already '
            'shows.',
    ],
    final all => [
      '${_formats.count(all.length, 'chart', 'charts')} whose screen already '
          'shows that kind.',
    ],
  };

  @override
  Future<List<String>> apply() async {
    final added = await _ref.read(stocksRepositoryProvider).importBackup(_plan);
    // New stocks need prices, and older purchases may need more history.
    if (added.stocks > 0 || added.purchases > 0) {
      unawaited(_ref.read(priceRefreshProvider.notifier).refresh());
    }
    final formats = _formats;
    return [
      if (added.stocks > 0) formats.count(added.stocks, 'stock', 'stocks'),
      if (added.purchases > 0)
        formats.count(added.purchases, 'purchase', 'purchases'),
      if (added.projections > 0)
        formats.count(added.projections, 'projection', 'projections'),
      if (added.charts > 0) formats.count(added.charts, 'chart', 'charts'),
    ];
  }
}

/// What the Stocks part of a backup holds now, for Settings: "1 stock",
/// "18 purchases", "3 charts". Null while it loads.
final stocksBackupSummaryProvider = Provider<List<String>?>((ref) {
  final stocks = ref.watch(stocksProvider).value;
  final purchases = ref.watch(purchasesProvider).value;
  final projections = ref.watch(projectionsProvider).value;
  final charts = ref.watch(allChartsProvider).value;
  if (stocks == null ||
      purchases == null ||
      projections == null ||
      charts == null) {
    return null;
  }
  return stocksDataSummary(
    StocksData(
      stocks: stocks,
      purchases: purchases,
      charts: charts,
      projections: projections,
    ),
    ref.watch(formatsProvider),
  );
});

/// What Stocks keeps on this device now, for the dialog that removes it
/// from home (see [stocksDataSummary]).
Future<List<String>> stocksSummary(Ref ref) async => stocksDataSummary(
  await ref.read(stocksRepositoryProvider).data(),
  ref.read(formatsProvider),
);

/// What [data] holds: "1 stock", "18 purchases", "1 projection", "3 charts",
/// leaving out what there's none of. Charts count on the overview and on
/// the stocks that are there.
List<String> stocksDataSummary(StocksData data, Formats formats) {
  final ids = {for (final stock in data.stocks) stock.id};
  var charts = 0;
  for (final MapEntry(key: scope, value: list) in data.charts.entries) {
    if (scope.isOverview || ids.contains(scope.stockId)) {
      charts += list.length;
    }
  }
  return [
    if (data.stocks.isNotEmpty)
      formats.count(data.stocks.length, 'stock', 'stocks'),
    if (data.purchases.isNotEmpty)
      formats.count(data.purchases.length, 'purchase', 'purchases'),
    if (data.projections.isNotEmpty)
      formats.count(data.projections.length, 'projection', 'projections'),
    if (charts > 0) formats.count(charts, 'chart', 'charts'),
  ];
}
