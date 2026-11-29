import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast.dart' show Database;

import '../backup/backup_section.dart';
import 'stocks/data/stocks_repository.dart';
import 'stocks/state/price_refresh.dart';
import 'stocks/state/stock_actions.dart';
import 'stocks/state/stocks_backup_section.dart';

/// One utility: its tile on home, the path it opens, and what it keeps on
/// the device.
@immutable
class Utility {
  const Utility({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.path,
    required this.hasData,
    required this.summary,
    required this.deleteData,
  });

  /// Its name in the saved home list, and its part's key in the backup
  /// file.
  final String id;
  final String name;

  /// One line on the add screen: "Purchases, prices and profit".
  final String description;
  final IconData icon;

  /// A route nested under `/` (see `app_router.dart`), so back leads home.
  final String path;

  /// Whether it keeps data on this device. Read once, when preferences from
  /// before the home list are brought up to date.
  final Future<bool> Function(Database db) hasData;

  /// What it keeps on this device now, for the remove dialog: "1 stock",
  /// "18 purchases"; empty when nothing.
  final Future<List<String>> Function(Ref ref) summary;

  /// Deletes everything it keeps on this device.
  final Future<void> Function(Ref ref) deleteData;

  /// Whether [location] (a path) is one of its pages.
  bool owns(String location) =>
      location == path || location.startsWith('$path/');

  @override
  String toString() => 'Utility($id)';
}

/// Every utility, in the order of the add screen.
final utilities = <Utility>[
  Utility(
    id: 'stocks',
    name: 'Stocks',
    description: 'Purchases, prices and profit',
    icon: Icons.show_chart,
    path: '/stocks',
    hasData: (db) => StocksRepository(db).hasData(),
    summary: stocksSummary,
    deleteData: (ref) => ref.read(stockActionsProvider).deleteEverything(),
  ),
];

/// [utilities], for the screens (tests add made-up ones).
final utilitiesProvider = Provider<List<Utility>>((ref) => utilities);

/// The ids of the utilities that keep data on this device.
Future<List<String>> utilitiesWithData(Database db) async => [
  for (final utility in utilities)
    if (await utility.hasData(db)) utility.id,
];

/// Providers the utilities start with the app; they stay alive for the
/// app's lifetime. Stocks fetches its prices once at every start.
final startupProviders = <ProviderListenable<Object?>>[priceRefreshProvider];

/// Brings each utility's stored data to the current format when the app
/// opens (`main()`, and the tests' app).
Future<void> prepareUtilities(Database db) => StocksRepository(db).prepare();

/// Each utility's part of the backup file, under its utility's [Utility.id].
final backupSectionsProvider = Provider<List<BackupSection>>(
  (ref) => [StocksBackupSection(ref)],
);

/// What a backup holds now, for Settings: "1 stock", "18 purchases". Null
/// while it loads.
final backupSummaryProvider = Provider<List<String>?>(
  (ref) => ref.watch(stocksBackupSummaryProvider),
);
