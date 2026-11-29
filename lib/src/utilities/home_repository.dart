import 'package:sembast/sembast.dart';

import 'utility.dart';

/// The utilities on home, in the database's `home` store: one record per
/// utility on home, keyed by its id, its value [Utility.toJson]
/// (`{"order": 0}` for the first tile).
class HomeRepository {
  HomeRepository(this._db);

  final Database _db;

  static final _home = stringMapStoreFactory.store('home');

  static final _byOrder = Finder(
    sortOrders: [SortOrder('order'), SortOrder(Field.key)],
  );

  /// The utilities of [utilities] that are on home, in order, each with its
  /// [Utility.order]. Synchronous: sembast keeps everything in memory once
  /// the database is open, so home is there at the first frame.
  List<Utility> loadNow(List<Utility> utilities) => [
    for (final record in _home.findSync(_db, finder: _byOrder))
      ?Utility.fromJson(record.key, record.value, utilities),
  ];

  /// [loadNow], waiting for the database.
  Future<List<Utility>> load(List<Utility> utilities) async => [
    for (final record in await _home.find(_db, finder: _byOrder))
      ?Utility.fromJson(record.key, record.value, utilities),
  ];

  /// Makes [home] the utilities on home, each at its [Utility.order].
  Future<void> save(List<Utility> home) => _db.transaction((txn) async {
    await _home.delete(txn);
    for (final utility in home) {
      await _home.record(utility.id).put(txn, utility.toJson());
    }
  });
}
