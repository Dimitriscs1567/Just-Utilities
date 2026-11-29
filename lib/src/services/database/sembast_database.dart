import 'package:sembast/sembast.dart';

import 'app_database.dart';

/// [DatabaseSession] on sembast: the database itself, or a transaction.
class SembastSession implements DatabaseSession {
  SembastSession(this._client);

  final DatabaseClient _client;

  static StoreRef<K, Map<String, Object?>> _store<K extends Object>(
    Collection<K> collection,
  ) => StoreRef<K, Map<String, Object?>>(collection.name);

  static Finder _finder(DataQuery query) => Finder(
    filter: switch (query.where) {
      (final field, final value) => Filter.equals(field, value),
      null => null,
    },
    sortOrders: [
      for (final field in query.sortBy)
        SortOrder(field == DataQuery.key ? Field.key : field),
    ],
  );

  static List<DataRecord<K>> _records<K extends Object>(
    List<RecordSnapshot<K, Map<String, Object?>>> snapshots,
  ) => [
    for (final snapshot in snapshots) DataRecord(snapshot.key, snapshot.value),
  ];

  @override
  Future<Map<String, Object?>?> get<K extends Object>(
    Collection<K> collection,
    K key,
  ) => _store(collection).record(key).get(_client);

  @override
  Future<List<DataRecord<K>>> find<K extends Object>(
    Collection<K> collection, [
    DataQuery query = const DataQuery(),
  ]) async =>
      _records(await _store(collection).find(_client, finder: _finder(query)));

  @override
  Future<K> add<K extends Object>(
    Collection<K> collection,
    Map<String, Object?> value,
  ) => _store(collection).add(_client, value);

  @override
  Future<void> put<K extends Object>(
    Collection<K> collection,
    K key,
    Map<String, Object?> value,
  ) => _store(collection).record(key).put(_client, value);

  @override
  Future<void> delete<K extends Object>(Collection<K> collection, K key) =>
      _store(collection).record(key).delete(_client);

  @override
  Future<void> deleteWhere<K extends Object>(
    Collection<K> collection, [
    DataQuery query = const DataQuery(),
  ]) => _store(collection).delete(_client, finder: _finder(query));
}

/// [AppDatabase] on sembast (`sembast_io` on native platforms,
/// `sembast_web`'s IndexedDB on web, memory in tests).
class SembastAppDatabase extends SembastSession implements AppDatabase {
  SembastAppDatabase(this._database) : super(_database);

  final Database _database;

  @override
  int get version => _database.version;

  @override
  Future<T> transaction<T>(
    Future<T> Function(DatabaseSession session) action,
  ) => _database.transaction((txn) => action(SembastSession(txn)));

  @override
  List<DataRecord<K>> findNow<K extends Object>(
    Collection<K> collection, [
    DataQuery query = const DataQuery(),
  ]) => SembastSession._records(
    SembastSession._store(collection)
        .findSync(_database, finder: SembastSession._finder(query)),
  );

  @override
  Stream<List<DataRecord<K>>> watch<K extends Object>(
    Collection<K> collection, [
    DataQuery query = const DataQuery(),
  ]) =>
      SembastSession._store(collection)
          .query(finder: SembastSession._finder(query))
          .onSnapshots(_database)
          .map(SembastSession._records);

  @override
  Stream<Map<String, Object?>?> watchRecord<K extends Object>(
    Collection<K> collection,
    K key,
  ) =>
      SembastSession._store(collection)
          .record(key)
          .onSnapshot(_database)
          .map((record) => record?.value);

  @override
  Future<void> close() => _database.close();
}
