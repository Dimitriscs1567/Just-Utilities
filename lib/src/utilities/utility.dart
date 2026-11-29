import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

import '../backup/backup_section.dart';
import 'stocks/state/price_refresh.dart';
import 'stocks/state/stock_actions.dart';
import 'stocks/state/stocks_backup_section.dart';

/// One utility: its tile on home, the path it opens, what it keeps on the
/// device, and its place on home ([order]).
///
/// A utility on home is saved in the database's `home` store as
/// `"<id>": {"order": 0}`, read and written only through [fromJson] and
/// [toJson]; the rest of it is defined in code ([utilities]).
@immutable
class Utility {
  const Utility({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.path,
    required this.summary,
    required this.deleteData,
    this.order,
  });

  /// The utility of [utilities] that the home record [id] names, at the
  /// place [json] saves; null for an id this version doesn't have.
  static Utility? fromJson(
    String id,
    Map<String, Object?> json,
    List<Utility> utilities,
  ) {
    for (final utility in utilities) {
      if (utility.id == id) {
        return utility.copyWith(order: json['order']! as int);
      }
    }
    return null;
  }

  /// Its key in the database's home store, and its part's key in the
  /// backup file.
  final String id;
  final String name;

  /// One line on the add screen: "Purchases, prices and profit".
  final String description;
  final IconData icon;

  /// A route nested under `/` (see `app_router.dart`), so back leads home.
  final String path;

  /// What it keeps on this device now, for the remove dialog: "1 stock",
  /// "18 purchases"; empty when nothing.
  final Future<List<String>> Function(Ref ref) summary;

  /// Deletes everything it keeps on this device.
  final Future<void> Function(Ref ref) deleteData;

  /// Its place on home: 0 for the first tile; null while it isn't on home.
  final int? order;

  /// Its home record's value (the record's key is [id]).
  Map<String, Object?> toJson() => {'order': order};

  Utility copyWith({int? order}) => Utility(
    id: id,
    name: name,
    description: description,
    icon: icon,
    path: path,
    summary: summary,
    deleteData: deleteData,
    order: order ?? this.order,
  );

  /// Whether [location] (a path) is one of its pages.
  bool owns(String location) =>
      location == path || location.startsWith('$path/');

  /// The same utility, wherever it is on home: utilities are equal when
  /// their ids are.
  @override
  bool operator ==(Object other) => other is Utility && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Utility($id, order: $order)';
}

/// Every utility, in the order of the add screen.
final utilities = <Utility>[
  Utility(
    id: 'stocks',
    name: 'Stocks',
    description: 'Purchases, prices and profit',
    icon: Icons.show_chart,
    path: '/stocks',
    summary: stocksSummary,
    deleteData: (ref) => ref.read(stockActionsProvider).deleteEverything(),
  ),
];

/// [utilities], for the screens (tests add made-up ones).
final utilitiesProvider = Provider<List<Utility>>((ref) => utilities);

/// Providers the utilities start with the app; they stay alive for the
/// app's lifetime. Stocks fetches its prices once at every start.
final startupProviders = <ProviderListenable<Object?>>[priceRefreshProvider];

/// Each utility's part of the backup file, under its utility's [Utility.id].
final backupSectionsProvider = Provider<List<BackupSection>>(
  (ref) => [StocksBackupSection(ref)],
);

/// What a backup holds now, for Settings: "1 stock", "18 purchases". Null
/// while it loads.
final backupSummaryProvider = Provider<List<String>?>(
  (ref) => ref.watch(stocksBackupSummaryProvider),
);
