import '../../models/rent/rent.dart';
import '../../models/rent/rent_backup.dart';
import '../../models/rent/rent_change.dart';
import '../../models/rent/rent_chart.dart';
import '../../models/rent/rent_payment.dart';
import '../../models/rent/rent_settings.dart';
import '../../models/shared/year_month.dart';
import '../../services/database/app_database.dart';

/// The user's Rent data: rents, their changes and payments, each screen's
/// charts and the currency picked to show amounts in. Every record is read
/// and written through its model's `fromJson` / `toJson`.
class RentRepository {
  RentRepository(this._db);

  final AppDatabase _db;

  static const _rents = Collection<int>(RentBackup.rentsStore);
  static const _changes = Collection<int>(RentBackup.changesStore);
  static const _payments = Collection<int>(RentBackup.paymentsStore);
  static const _charts = Collection<String>(RentBackup.chartsStore);
  static const _settings = Collection<String>(RentBackup.settingsStore);
  static const _settingsKey = RentBackup.settingsKey;

  static const _byKey = DataQuery(sortBy: [DataQuery.key]);

  /// `yyyy-MM` sorts in time order.
  static const _byMonth = DataQuery(sortBy: ['month', DataQuery.key]);

  /// `yyyy-MM-dd` sorts in time order.
  static const _byDate = DataQuery(sortBy: ['date', DataQuery.key]);

  /// Every rent, in the order they were added.
  Stream<List<Rent>> watchRents() => _db
      .watch(_rents, _byKey)
      .map(
        (records) => [for (final r in records) Rent.fromJson(r.key, r.value)],
      );

  /// Saves a new rent (returned with its id) or an edited one.
  Future<Rent> saveRent(Rent rent) async {
    final id = rent.id;
    if (id != null) {
      await _db.put(_rents, id, rent.toJson());
      return rent;
    }
    return rent.copyWith(id: await _db.add(_rents, rent.toJson()));
  }

  /// Deletes the rent with its changes, its payments and its page's charts.
  /// The database can give a deleted id to the next new record, so nothing
  /// may be left under it.
  Future<void> deleteRent(int id) => _db.transaction((session) async {
    await session.deleteWhere(_changes, DataQuery(where: ('rentId', id)));
    await session.deleteWhere(_payments, DataQuery(where: ('rentId', id)));
    await session.delete(_charts, RentScope.rent(id).key);
    await session.delete(_rents, id);
  });

  /// Every rent change, by month.
  Stream<List<RentChange>> watchChanges() => _db
      .watch(_changes, _byMonth)
      .map(
        (records) => [
          for (final r in records) RentChange.fromJson(r.key, r.value),
        ],
      );

  /// Saves a new change (returned with its id) or an edited one.
  Future<RentChange> saveChange(RentChange change) async {
    final id = change.id;
    if (id != null) {
      await _db.put(_changes, id, change.toJson());
      return change;
    }
    return change.copyWith(id: await _db.add(_changes, change.toJson()));
  }

  Future<void> deleteChange(int id) => _db.delete(_changes, id);

  /// Every payment, by date.
  Stream<List<RentPayment>> watchPayments() => _db
      .watch(_payments, _byDate)
      .map(
        (records) => [
          for (final r in records) RentPayment.fromJson(r.key, r.value),
        ],
      );

  /// Saves a new payment (returned with its id) or an edited one.
  Future<RentPayment> savePayment(RentPayment payment) async {
    final id = payment.id;
    if (id != null) {
      await _db.put(_payments, id, payment.toJson());
      return payment;
    }
    return payment.copyWith(id: await _db.add(_payments, payment.toJson()));
  }

  Future<void> deletePayment(int id) => _db.delete(_payments, id);

  /// The charts on [scope]'s screen, in order; none until the user adds
  /// some.
  Stream<List<RentChart>> watchCharts(RentScope scope) => _db
      .watchRecord(_charts, scope.key)
      .map((json) => json == null ? const [] : RentChart.listFromJson(json));

  /// Every screen's charts.
  Stream<Map<RentScope, List<RentChart>>> watchAllCharts() =>
      _db.watch(_charts).map(_chartsByScope);

  Future<void> saveCharts(RentScope scope, List<RentChart> charts) =>
      _db.put(_charts, scope.key, RentChart.listToJson(charts));

  static Map<RentScope, List<RentChart>> _chartsByScope(
    List<DataRecord<String>> records,
  ) => {
    for (final r in records)
      ?RentScope.fromKey(r.key): RentChart.listFromJson(r.value),
  };

  /// The currency the user picked on the chip; null until they pick one.
  Stream<RentSettings?> watchSettings() => _db
      .watchRecord(_settings, _settingsKey)
      .map((json) => json == null ? null : RentSettings.fromJson(json));

  Future<void> saveSettings(RentSettings settings) =>
      _db.put(_settings, _settingsKey, settings.toJson());

  /// Everything at one moment: what a backup holds.
  Future<RentData> data() => _db.transaction((session) async {
    final (rents, changes, payments, charts, settings) = await (
      session.find(_rents, _byKey),
      session.find(_changes, _byMonth),
      session.find(_payments, _byDate),
      session.find(_charts),
      session.get(_settings, _settingsKey),
    ).wait;
    return RentData(
      rents: [for (final r in rents) Rent.fromJson(r.key, r.value)],
      changes: [for (final r in changes) RentChange.fromJson(r.key, r.value)],
      payments: [
        for (final r in payments) RentPayment.fromJson(r.key, r.value),
      ],
      charts: _chartsByScope(charts),
      settings: settings == null ? null : RentSettings.fromJson(settings),
    );
  });

  /// Adds what [plan] adds, in one transaction, and says what it added.
  /// Anything that has appeared here since the plan was made is skipped (a
  /// uuid, a change for the same month, a kind of chart on its screen), so
  /// importing twice adds nothing the second time. A change or payment is
  /// added under the rent of its uuid, here already or added with it, and
  /// only when that rent is in the backup's currency.
  Future<ImportedRent> importBackup(RentImport plan) => _db.transaction((
    session,
  ) async {
    final rents = <String, (int, Rent)>{};
    for (final r in await session.find(_rents)) {
      final rent = Rent.fromJson(r.key, r.value);
      rents[rent.uuid] = (r.key, rent);
    }
    var addedRents = 0;
    for (final rent in plan.newRents) {
      if (rents.containsKey(rent.uuid)) continue;
      rents[rent.uuid] = (await session.add(_rents, rent.toJson()), rent);
      addedRents++;
    }
    // The rent a change or payment joins: here, and in the backup's
    // currency.
    (int, Rent)? joining(String rentUuid) => switch (rents[rentUuid]) {
      final here? when here.$2.currency == plan.rent(rentUuid).currency => here,
      _ => null,
    };

    final changes = [
      for (final r in await session.find(_changes))
        RentChange.fromJson(r.key, r.value),
    ];
    final changeIds = {for (final change in changes) change.uuid};
    final taken = <(int, YearMonth)>{
      for (final change in changes) (change.rentId, change.month),
    };
    var addedChanges = 0;
    for (final change in plan.newChanges) {
      final rent = joining(change.rentUuid);
      if (rent == null ||
          !change.month.isAfter(rent.$2.firstMonth) ||
          !changeIds.add(change.uuid) ||
          !taken.add((rent.$1, change.month))) {
        continue;
      }
      await session.add(_changes, change.toChange(rent.$1).toJson());
      addedChanges++;
    }

    final paymentIds = {
      for (final r in await session.find(_payments))
        RentPayment.fromJson(r.key, r.value).uuid,
    };
    var addedPayments = 0;
    for (final payment in plan.newPayments) {
      final rent = joining(payment.rentUuid);
      if (rent == null || !paymentIds.add(payment.uuid)) continue;
      await session.add(_payments, payment.toPayment(rent.$1).toJson());
      addedPayments++;
    }

    final lists = _chartsByScope(await session.find(_charts));
    final chartIds = {
      for (final list in lists.values)
        for (final chart in list) chart.uuid,
    };
    final changed = <RentScope>{};
    var addedCharts = 0;
    for (final item in plan.newCharts) {
      final scope = switch (item.rentUuid) {
        final uuid? => switch (rents[uuid]) {
          (final id, _)? => RentScope.rent(id),
          null => null,
        },
        null => const RentScope.overview(),
      };
      if (scope == null) continue;
      final list = lists.putIfAbsent(scope, () => []);
      if (list.any((here) => here.kind == item.chart.kind) ||
          !chartIds.add(item.chart.uuid)) {
        continue;
      }
      list.add(item.chart);
      changed.add(scope);
      addedCharts++;
    }
    for (final scope in changed) {
      await session.put(
        _charts,
        scope.key,
        RentChart.listToJson(lists[scope]!),
      );
    }

    final settings = plan.settings;
    if (settings != null &&
        await session.get(_settings, _settingsKey) == null) {
      await session.put(_settings, _settingsKey, settings.toJson());
    }
    return (
      rents: addedRents,
      changes: addedChanges,
      payments: addedPayments,
      charts: addedCharts,
    );
  });

  /// Deletes everything Rent keeps: rents, changes, payments, charts and the
  /// currency picked.
  Future<void> deleteAll() => _db.transaction((session) async {
    await session.deleteWhere(_rents);
    await session.deleteWhere(_changes);
    await session.deleteWhere(_payments);
    await session.deleteWhere(_charts);
    await session.deleteWhere(_settings);
  });
}
