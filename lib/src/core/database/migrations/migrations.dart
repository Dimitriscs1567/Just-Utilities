import 'package:sembast/sembast.dart';

import 'database_migration.dart';
import 'v002_home_list.dart';

/// Every change of the database's format, in version order. Each brings a
/// database from the version before it to its own; version 1, the first
/// format, needs none, and the newest one's version is the one the app
/// saves (`databaseVersion`). A new migration goes at the end, in a file of
/// its own (see [DatabaseMigration]).
const databaseMigrations = <DatabaseMigration>[v002HomeList];

/// sembast's `onVersionChanged` for the app's database: runs, in order,
/// every migration after [oldVersion] up to [newVersion]. A new database
/// ([oldVersion] 0) needs none: it starts in the current format. It all runs
/// in the transaction that opens the database and saves the new version, so
/// a migration that fails leaves the database as it was.
Future<void> migrateDatabase(
  Database db,
  int oldVersion,
  int newVersion,
) async {
  if (oldVersion == 0) return;
  for (final migration in databaseMigrations) {
    if (migration.version > oldVersion && migration.version <= newVersion) {
      await migration.migrate(db);
    }
  }
}
