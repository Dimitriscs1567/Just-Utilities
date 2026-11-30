import '../../models/shared/fx_rates.dart';
import '../../services/database/app_database.dart';

/// The latest ECB rates the app fetched, shared by every utility that
/// converts (Stocks' overall, Finances' totals). They can be fetched again,
/// so they aren't part of a backup, and removing a utility keeps them.
class ExchangeRates {
  ExchangeRates(this._db);

  final AppDatabase _db;

  static const _fxRates = Collection<String>('fxRates');
  static const _latest = 'latest';

  /// The latest rates; null until first fetched.
  Stream<FxRates?> watch() => _db
      .watchRecord(_fxRates, _latest)
      .map((json) => json == null ? null : FxRates.fromJson(json));

  Future<FxRates?> latest() async {
    final json = await _db.get(_fxRates, _latest);
    return json == null ? null : FxRates.fromJson(json);
  }

  Future<void> save(FxRates rates) =>
      _db.put(_fxRates, _latest, rates.toJson());
}
