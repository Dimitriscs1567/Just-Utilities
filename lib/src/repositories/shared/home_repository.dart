import '../../models/shared/utility.dart';
import '../../services/database/app_database.dart';

/// The utilities on home, in the database's `home` collection: one record
/// per utility on home, keyed by its id, its value [Utility.toJson]
/// (`{"order": 0}` for the first tile).
class HomeRepository {
  HomeRepository(this._db);

  final AppDatabase _db;

  static const _home = Collection<String>('home');

  static const _byOrder = DataQuery(sortBy: ['order', DataQuery.key]);

  /// The utilities of [utilities] that are on home, in order, each with its
  /// [Utility.order]. At once ([AppDatabase.findNow]), so home is there at
  /// the first frame.
  List<Utility> loadNow(List<Utility> utilities) => [
    for (final record in _db.findNow(_home, _byOrder))
      ?Utility.fromJson(record.key, record.value, utilities),
  ];

  /// [loadNow], waiting for the database.
  Future<List<Utility>> load(List<Utility> utilities) async => [
    for (final record in await _db.find(_home, _byOrder))
      ?Utility.fromJson(record.key, record.value, utilities),
  ];

  /// Makes [home] the utilities on home, each at its [Utility.order].
  Future<void> save(List<Utility> home) => _db.transaction((session) async {
    await session.deleteWhere(_home);
    for (final utility in home) {
      await session.put(_home, utility.id, utility.toJson());
    }
  });
}
