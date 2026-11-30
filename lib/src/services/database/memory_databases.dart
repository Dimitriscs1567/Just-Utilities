import 'package:sembast/sembast_memory.dart';

import '../migrations/migrations.dart';
import 'app_database.dart';
import 'sembast_database.dart';

/// In-memory databases made like the app's, for tests. A database closed
/// and opened again in the same [MemoryDatabases] keeps its records.
class MemoryDatabases {
  final _factory = newDatabaseFactoryMemory();

  /// Opens [name] as the app opens its database: at [schemaVersion],
  /// migrating one saved at an older version ([migrateDatabase]).
  Future<AppDatabase> open([String name = 'test.db']) async =>
      SembastAppDatabase(
        await _factory.openDatabase(
          name,
          version: schemaVersion,
          onVersionChanged: migrateDatabase,
        ),
      );

  /// Opens [name] at [version] without migrating, as an older version of
  /// the app left it.
  Future<AppDatabase> openAt(int version, [String name = 'test.db']) async =>
      SembastAppDatabase(await _factory.openDatabase(name, version: version));
}
