import '../migrations/migrations.dart';
import 'database_opener_io.dart'
    if (dart.library.js_interop) 'database_opener_web.dart';
import 'database_session.dart';
import 'sembast_database.dart';

export 'database_session.dart';

/// The app's database as the rest of the app sees it: named collections of
/// JSON records. Which database engine keeps them (sembast) is known only
/// in this folder, so changing it changes only this folder; repositories
/// use nothing but these types.
abstract interface class AppDatabase implements DatabaseSession {
  /// The format version its records are saved in ([schemaVersion] once
  /// opened by [openAppDatabase]).
  int get version;

  /// Runs [action], whose reads and writes go through the session it's
  /// given: everything it writes is saved together, or nothing if it
  /// throws.
  Future<T> transaction<T>(Future<T> Function(DatabaseSession session) action);

  /// [find], at once: the app's database keeps its records in memory, so
  /// they can be read before the first frame.
  List<DataRecord<K>> findNow<K extends Object>(
    Collection<K> collection, [
    DataQuery query,
  ]);

  /// [find]'s answer now and after every change to [collection].
  Stream<List<DataRecord<K>>> watch<K extends Object>(
    Collection<K> collection, [
    DataQuery query,
  ]);

  /// The value of [key] in [collection] (null while there's none) now and
  /// after every change to it.
  Stream<Map<String, Object?>?> watchRecord<K extends Object>(
    Collection<K> collection,
    K key,
  );

  Future<void> close();
}

/// The database's file name (IndexedDB's database name on web).
const databaseName = 'just_utilities.db';

/// Opens the app's database (a file in the app support directory; IndexedDB
/// on web) at [schemaVersion], bringing one saved by an older version up to
/// it with the migrations backups share ([migrateDatabase]).
Future<AppDatabase> openAppDatabase() async => SembastAppDatabase(
  await openDatabaseNamed(
    databaseName,
    version: schemaVersion,
    onVersionChanged: migrateDatabase,
  ),
);
