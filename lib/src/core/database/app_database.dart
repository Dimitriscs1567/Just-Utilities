import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sembast/sembast.dart';

import 'database_opener_io.dart'
    if (dart.library.js_interop) 'database_opener_web.dart';
import 'migrations/migrations.dart';

/// The app's sembast database: a file in the app support directory on
/// native platforms, IndexedDB on web.
const databaseName = 'just_utilities.db';

/// The format this version of the app saves: the newest migration's version
/// (1, the first format, needs no migration). To change the format, add a
/// migration in `migrations/` (see CLAUDE.md, "Database").
int get databaseVersion =>
    databaseMigrations.isEmpty ? 1 : databaseMigrations.last.version;

/// Opens the app's database, bringing one saved by an older version to
/// [databaseVersion] ([migrateDatabase]).
Future<Database> openAppDatabase() => openDatabaseNamed(
  databaseName,
  version: databaseVersion,
  onVersionChanged: migrateDatabase,
);

/// Opened in `main()` before the app starts and provided with an override.
final databaseProvider = Provider<Database>(
  (ref) => throw UnimplementedError('databaseProvider is overridden'),
);
