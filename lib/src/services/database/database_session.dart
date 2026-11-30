/// Reads and writes on named collections of JSON records, whoever keeps
/// them: the app's database (or one of its transactions), or a backup
/// file's stores held in memory while migrations change them
/// (`services/migrations/`).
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
