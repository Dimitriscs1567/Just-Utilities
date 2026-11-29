import 'package:sembast/sembast.dart';

import 'database_migration.dart';

/// Version 2 (2026-11-29): the home list.
///
/// Version 1 showed every utility on home. From version 2, home shows only
/// the utilities the user put there, saved in a new store:
///
/// - `home` (string key: the utility's id): `{"order": 0}`, the utility's
///   place on home (0 for the first tile).
///
/// A version 1 database gets on home each utility that has data, so no
/// data is on the device without its tile. Version 1 had one utility,
/// Stocks (id `stocks`), which has data when its `stocks` or `projections`
/// store has a record. Charts alone don't count: version 1 made the
/// overview's charts by itself. Without data, home starts empty.
const v002HomeList = DatabaseMigration(version: 2, migrate: _migrate);

Future<void> _migrate(Database db) async {
  final home = stringMapStoreFactory.store('home');
  final stocks = intMapStoreFactory.store('stocks');
  final projections = intMapStoreFactory.store('projections');

  if (await stocks.count(db) > 0 || await projections.count(db) > 0) {
    await home.record('stocks').put(db, {'order': 0});
  }
}
