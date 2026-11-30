import '../database/database_session.dart';

/// Stores held in memory and read and written as the database is (through
/// [DatabaseSession]): a backup file's stores while the migrations bring
/// them to the current version. Records are kept by key and returned in
/// key order, like the database's; values are copied in and out, so
/// nothing outside changes them.
class MemoryStores implements DatabaseSession {
  /// Holds [stores]: each store's records by key (an int or a string).
  MemoryStores(Map<String, Map<Object, Map<String, Object?>>> stores)
    : _stores = {
        for (final MapEntry(key: name, value: records) in stores.entries)
          name: {
            for (final MapEntry(:key, :value) in records.entries)
              key: _copy(value),
          },
      };

  final Map<String, Map<Object, Map<String, Object?>>> _stores;

  /// Every store that has records, each with its records by key, in key
  /// order.
  Map<String, Map<Object, Map<String, Object?>>> get stores => {
    for (final MapEntry(key: name, value: records) in _stores.entries)
      if (records.isNotEmpty)
        name: {
          for (final key in _sortedKeys(records)) key: _copy(records[key]!),
        },
  };

  @override
  Future<Map<String, Object?>?> get<K extends Object>(
    Collection<K> collection,
    K key,
  ) async {
    final value = _stores[collection.name]?[key];
    return value == null ? null : _copy(value);
  }

  @override
  Future<List<DataRecord<K>>> find<K extends Object>(
    Collection<K> collection, [
    DataQuery query = const DataQuery(),
  ]) async => [
    for (final (key, value) in _picked(collection.name, query))
      DataRecord(key as K, _copy(value)),
  ];

  @override
  Future<K> add<K extends Object>(
    Collection<K> collection,
    Map<String, Object?> value,
  ) async {
    final records = _stores.putIfAbsent(collection.name, () => {});
    final K key;
    if (0 is K) {
      // Int keys count up from the largest, as the database's do.
      var last = 0;
      for (final key in records.keys) {
        if (key is int && key > last) last = key;
      }
      key = (last + 1) as K;
    } else {
      var next = records.length + 1;
      while (records.containsKey('$next')) {
        next++;
      }
      key = '$next' as K;
    }
    records[key] = _copy(value);
    return key;
  }

  @override
  Future<void> put<K extends Object>(
    Collection<K> collection,
    K key,
    Map<String, Object?> value,
  ) async {
    _stores.putIfAbsent(collection.name, () => {})[key] = _copy(value);
  }

  @override
  Future<void> delete<K extends Object>(Collection<K> collection, K key) async {
    _stores[collection.name]?.remove(key);
  }

  @override
  Future<void> deleteWhere<K extends Object>(
    Collection<K> collection, [
    DataQuery query = const DataQuery(),
  ]) async {
    final records = _stores[collection.name];
    if (records == null) return;
    for (final (key, _) in _picked(collection.name, query)) {
      records.remove(key);
    }
  }

  /// The records of [store] that [query] picks, in its order (key order
  /// within equal values).
  List<(Object, Map<String, Object?>)> _picked(String store, DataQuery query) {
    final records = _stores[store] ?? const {};
    final where = query.where;
    final picked = [
      for (final key in _sortedKeys(records))
        if (where == null || records[key]![where.$1] == where.$2)
          (key, records[key]!),
    ];
    if (query.sortBy.isNotEmpty) {
      picked.sort((a, b) {
        for (final field in query.sortBy) {
          final order = field == DataQuery.key
              ? _compare(a.$1, b.$1)
              : _compare(a.$2[field], b.$2[field]);
          if (order != 0) return order;
        }
        return _compare(a.$1, b.$1);
      });
    }
    return picked;
  }

  static List<Object> _sortedKeys(Map<Object, Object?> records) =>
      [...records.keys]..sort(_compare);

  /// Orders values as the database sorts them: null first, then numbers,
  /// strings and booleans each among their kind.
  static int _compare(Object? a, Object? b) => switch ((a, b)) {
    (null, null) => 0,
    (null, _) => -1,
    (_, null) => 1,
    (final num a, final num b) => a.compareTo(b),
    (final String a, final String b) => a.compareTo(b),
    (final bool a, final bool b) => a == b ? 0 : (a ? 1 : -1),
    (final a, final b) => _rank(a).compareTo(_rank(b)),
  };

  static int _rank(Object? value) => switch (value) {
    null => 0,
    bool() => 1,
    num() => 2,
    String() => 3,
    _ => 4,
  };

  static Map<String, Object?> _copy(Map<String, Object?> value) => {
    for (final MapEntry(:key, :value) in value.entries) key: _copyValue(value),
  };

  static Object? _copyValue(Object? value) => switch (value) {
    final Map<String, Object?> map => _copy(map),
    final List<Object?> list => [for (final item in list) _copyValue(item)],
    _ => value,
  };
}
