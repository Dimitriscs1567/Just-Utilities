import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast.dart' show Database;

import '../backup/backup_section.dart';
import 'stocks/data/stocks_repository.dart';
import 'stocks/state/price_refresh.dart';
import 'stocks/state/stocks_backup_section.dart';

/// One utility on the home screen: its tile and the path it opens.
@immutable
class Utility {
  const Utility({required this.name, required this.icon, required this.path});

  final String name;
  final IconData icon;

  /// A route nested under `/` (see `app_router.dart`), so back leads home.
  final String path;
}

/// Every utility, in the order of the home screen's tiles.
const utilities = <Utility>[
  Utility(name: 'Stocks', icon: Icons.show_chart, path: '/stocks'),
];

/// Providers the utilities start with the app; they stay alive for the
/// app's lifetime. Stocks fetches its prices once at every start.
final startupProviders = <ProviderListenable<Object?>>[priceRefreshProvider];

/// Brings each utility's stored data to the current format when the app
/// opens (`main()`, and the tests' app).
Future<void> prepareUtilities(Database db) => StocksRepository(db).prepare();

/// Each utility's part of the backup file.
final backupSectionsProvider = Provider<List<BackupSection>>(
  (ref) => [StocksBackupSection(ref)],
);

/// What a backup holds now, for Settings: "1 stock", "18 purchases". Null
/// while it loads.
final backupSummaryProvider = Provider<List<String>?>(
  (ref) => ref.watch(stocksBackupSummaryProvider),
);
