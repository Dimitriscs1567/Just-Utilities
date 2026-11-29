import 'database_opener_io.dart'
    if (dart.library.js_interop) 'database_opener_web.dart';
import 'migrations/migrations.dart';
import 'sembast_database.dart';

/// The app's database as the rest of the app sees it: named collections of
/// JSON records. Which database engine keeps them (sembast) is known only
/// in this folder, so changing it changes only this folder; repositories
/// use nothing but these types.
abstract interface class AppDatabase implements DatabaseSession {
  /// The format version its records are saved in ([databaseVersion] once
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

/// Reads and writes, on the database itself or inside one of its
/// transactions ([AppDatabase.transaction]).
abstract interface class DatabaseSession {
  /// The value of [key] in [collection]; null when there's none.
  Future<Map<String, Object?>?> get<K extends Object>(
    Collection<K> collection,
    K key,
  );

  /// The records [query] picks, in its order.
  Future<List<DataRecord<K>>> find<K extends Object>(
    Collection<K> collection, [
    DataQuery query,
  ]);

  /// Saves [value] as a new record and returns its key, which the database
  /// picks (int keys count up).
  Future<K> add<K extends Object>(
    Collection<K> collection,
    Map<String, Object?> value,
  );

  /// Saves [value] under [key], replacing what was there.
  Future<void> put<K extends Object>(
    Collection<K> collection,
    K key,
    Map<String, Object?> value,
  );

  Future<void> delete<K extends Object>(Collection<K> collection, K key);

  /// Deletes the records [query] picks: every one without
  /// [DataQuery.where].
  Future<void> deleteWhere<K extends Object>(
    Collection<K> collection, [
    DataQuery query,
  ]);
}

/// A named collection of JSON records whose keys are [K]: `int` (the
/// database picks a new record's key) or `String`.
class Collection<K extends Object> {
  const Collection(this.name);

  final String name;

  @override
  String toString() => 'Collection($name)';
}

/// A record of a collection: its key and its JSON value.
class DataRecord<K extends Object> {
  const DataRecord(this.key, this.value);

  final K key;
  final Map<String, Object?> value;
}

/// Which records of a collection, in which order.
class DataQuery {
  const DataQuery({this.where, this.sortBy = const []});

  /// Sorts by the records' keys in [sortBy].
  static const key = '_key';

  /// Only the records whose field (the first) equals the value (the
  /// second); every record when null.
  final (String, Object?)? where;

  /// Fields to sort by, the first first; [key] for the records' keys.
  /// Unsorted answers come in key order.
  final List<String> sortBy;
}

/// The database's file name (IndexedDB's database name on web).
const databaseName = 'just_utilities.db';

/// The format this version of the app saves: the newest migration's version
/// (1, the first format, needs no migration). To change the format, add a
/// migration in `migrations/` (see CLAUDE.md, "Database").
int get databaseVersion =>
    databaseMigrations.isEmpty ? 1 : databaseMigrations.last.version;

/// Opens the app's database (a file in the app support directory; IndexedDB
/// on web), bringing one saved by an older version to [databaseVersion]
/// ([migrateDatabase]).
Future<AppDatabase> openAppDatabase() async => SembastAppDatabase(
  await openDatabaseNamed(
    databaseName,
    version: databaseVersion,
    onVersionChanged: migrateDatabase,
  ),
);
