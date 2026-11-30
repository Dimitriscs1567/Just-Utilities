import '../database/database_session.dart';
import 'migration.dart';

/// Version 2 (2026-11-29): the home list.
///
/// Version 1 showed every utility on home. From version 2, home shows only
/// the utilities the user put there, saved in a new store:
///
/// - `home` (string key: the utility's id): `{"order": 0}`, the utility's
///   place on home (0 for the first tile).
///
/// Stores saved at version 1 get on home each utility that has data, so no
/// data is on the device without its tile. Version 1 had one utility,
/// Stocks (id `stocks`), which has data when its `stocks` or `projections`
/// store has a record. Charts alone don't count: version 1 made the
/// overview's charts by itself. Without data, home starts empty. (Backups
/// don't carry the home list; one migrated from version 1 gets it and
/// leaves it unused.)
const v002HomeList = Migration(version: 2, migrate: _migrate);

Future<void> _migrate(DatabaseSession stores) async {
  const home = Collection<String>('home');
  const stocks = Collection<int>('stocks');
  const projections = Collection<int>('projections');

  if ((await stores.find(stocks)).isNotEmpty ||
      (await stores.find(projections)).isNotEmpty) {
    await stores.put(home, 'stocks', {'order': 0});
  }
}
