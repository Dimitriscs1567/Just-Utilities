import '../../models/cars/car.dart';
import '../../models/cars/car_km.dart';
import '../../models/cars/cars_backup.dart';
import '../../models/cars/cars_chart.dart';
import '../../models/cars/cars_settings.dart';
import '../../models/cars/tyre_fitting.dart';
import '../../models/cars/tyre_set.dart';
import '../../models/shared/local_date.dart';
import '../../models/shared/year_month.dart';
import '../../services/database/app_database.dart';

/// The user's Cars data: cars, their kilometers, sets of tyres and
/// fittings, each screen's charts and the currency of the totals. Every
/// record is read and written through its model's `fromJson` / `toJson`.
class CarsRepository {
  CarsRepository(this._db);

  final AppDatabase _db;

  static const _cars = Collection<int>(CarsBackup.carsStore);
  static const _km = Collection<int>(CarsBackup.kmStore);
  static const _tyres = Collection<int>(CarsBackup.tyresStore);
  static const _fittings = Collection<int>(CarsBackup.fittingsStore);
  static const _charts = Collection<String>(CarsBackup.chartsStore);
  static const _settings = Collection<String>(CarsBackup.settingsStore);
  static const _settingsKey = CarsBackup.settingsKey;

  static const _byKey = DataQuery(sortBy: [DataQuery.key]);

  /// `yyyy-MM` sorts in time order.
  static const _byMonth = DataQuery(sortBy: ['month', DataQuery.key]);

  /// `yyyy-MM-dd` sorts in time order.
  static const _byDate = DataQuery(sortBy: ['date', DataQuery.key]);

  /// Every car, in the order they were added.
  Stream<List<Car>> watchCars() => _db
      .watch(_cars, _byKey)
      .map(
        (records) => [for (final r in records) Car.fromJson(r.key, r.value)],
      );

  /// Saves a new car (returned with its id) or an edited one.
  Future<Car> saveCar(Car car) async {
    final id = car.id;
    if (id != null) {
      await _db.put(_cars, id, car.toJson());
      return car;
    }
    return car.copyWith(id: await _db.add(_cars, car.toJson()));
  }

  /// Deletes the car with its kilometers, tyres, fittings and its tabs'
  /// charts. The database can give a deleted id to the next new record, so
  /// nothing may be left under it.
  Future<void> deleteCar(int id) => _db.transaction((session) async {
    await session.deleteWhere(_km, DataQuery(where: ('carId', id)));
    await session.deleteWhere(_fittings, DataQuery(where: ('carId', id)));
    await session.deleteWhere(_tyres, DataQuery(where: ('carId', id)));
    await session.delete(_charts, CarsScope.car(id).key);
    await session.delete(_charts, CarsScope.tyres(id).key);
    await session.delete(_cars, id);
  });

  /// Every month of km, by month.
  Stream<List<CarKm>> watchKm() => _db
      .watch(_km, _byMonth)
      .map(
        (records) => [for (final r in records) CarKm.fromJson(r.key, r.value)],
      );

  /// Saves a new month (returned with its id) or an edited one.
  Future<CarKm> saveKm(CarKm entry) async {
    final id = entry.id;
    if (id != null) {
      await _db.put(_km, id, entry.toJson());
      return entry;
    }
    return entry.copyWith(id: await _db.add(_km, entry.toJson()));
  }

  Future<void> deleteKm(int id) => _db.delete(_km, id);

  /// Every set of tyres, in the order they were added.
  Stream<List<TyreSet>> watchTyres() => _db
      .watch(_tyres, _byKey)
      .map(
        (records) => [
          for (final r in records) TyreSet.fromJson(r.key, r.value),
        ],
      );

  /// Saves an edited set of tyres.
  Future<void> saveTyre(TyreSet tyre) =>
      _db.put(_tyres, tyre.id!, tyre.toJson());

  /// Adds a new set of tyres (returned with its id) and, when [fitting] is
  /// given, its first fitting (made for the set's new id), together.
  Future<TyreSet> addTyre(
    TyreSet tyre, {
    TyreFitting Function(int tyreId)? fitting,
  }) => _db.transaction((session) async {
    final added = tyre.copyWith(id: await session.add(_tyres, tyre.toJson()));
    if (fitting != null) {
      await session.add(_fittings, fitting(added.id!).toJson());
    }
    return added;
  });

  /// Deletes the set of tyres with its fittings.
  Future<void> deleteTyre(int id) => _db.transaction((session) async {
    await session.deleteWhere(_fittings, DataQuery(where: ('tyreId', id)));
    await session.delete(_tyres, id);
  });

  /// Every fitting, by date.
  Stream<List<TyreFitting>> watchFittings() => _db
      .watch(_fittings, _byDate)
      .map(
        (records) => [
          for (final r in records) TyreFitting.fromJson(r.key, r.value),
        ],
      );

  /// Saves a new fitting (returned with its id) or an edited one.
  Future<TyreFitting> saveFitting(TyreFitting fitting) async {
    final id = fitting.id;
    if (id != null) {
      await _db.put(_fittings, id, fitting.toJson());
      return fitting;
    }
    return fitting.copyWith(id: await _db.add(_fittings, fitting.toJson()));
  }

  Future<void> deleteFitting(int id) => _db.delete(_fittings, id);

  /// The charts on [scope]'s screen, in order; none until the user adds
  /// some.
  Stream<List<CarsChart>> watchCharts(CarsScope scope) => _db
      .watchRecord(_charts, scope.key)
      .map((json) => json == null ? const [] : CarsChart.listFromJson(json));

  /// Every screen's charts.
  Stream<Map<CarsScope, List<CarsChart>>> watchAllCharts() =>
      _db.watch(_charts).map(_chartsByScope);

  Future<void> saveCharts(CarsScope scope, List<CarsChart> charts) =>
      _db.put(_charts, scope.key, CarsChart.listToJson(charts));

  static Map<CarsScope, List<CarsChart>> _chartsByScope(
    List<DataRecord<String>> records,
  ) => {
    for (final r in records)
      ?CarsScope.fromKey(r.key): CarsChart.listFromJson(r.value),
  };

  /// The currency the user picked for the totals; null until they pick one.
  Stream<CarsSettings?> watchSettings() => _db
      .watchRecord(_settings, _settingsKey)
      .map((json) => json == null ? null : CarsSettings.fromJson(json));

  Future<void> saveSettings(CarsSettings settings) =>
      _db.put(_settings, _settingsKey, settings.toJson());

  /// Everything at one moment: what a backup holds.
  Future<CarsData> data() => _db.transaction((session) async {
    final (cars, km, tyres, fittings, charts, settings) = await (
      session.find(_cars, _byKey),
      session.find(_km, _byMonth),
      session.find(_tyres, _byKey),
      session.find(_fittings, _byDate),
      session.find(_charts),
      session.get(_settings, _settingsKey),
    ).wait;
    return CarsData(
      cars: [for (final r in cars) Car.fromJson(r.key, r.value)],
      km: [for (final r in km) CarKm.fromJson(r.key, r.value)],
      tyres: [for (final r in tyres) TyreSet.fromJson(r.key, r.value)],
      fittings: [
        for (final r in fittings) TyreFitting.fromJson(r.key, r.value),
      ],
      charts: _chartsByScope(charts),
      settings: settings == null ? null : CarsSettings.fromJson(settings),
    );
  });

  /// Adds what [plan] adds, in one transaction, and says what it added.
  /// Anything that has appeared here since the plan was made is skipped (a
  /// uuid, a month or a day its car has, a kind of chart on its screen), so
  /// importing twice adds nothing the second time. A month, set or fitting
  /// is added under the car of its uuid, here already or added with it (a
  /// fitting under the set of its uuid, of the same car), and never before
  /// the car was bought, as it's here.
  Future<ImportedCars> importBackup(CarsImport plan) => _db.transaction((
    session,
  ) async {
    final cars = <String, (int, Car)>{};
    for (final r in await session.find(_cars)) {
      final car = Car.fromJson(r.key, r.value);
      cars[car.uuid] = (r.key, car);
    }
    var addedCars = 0;
    for (final car in plan.newCars) {
      if (cars.containsKey(car.uuid)) continue;
      cars[car.uuid] = (await session.add(_cars, car.toJson()), car);
      addedCars++;
    }

    final km = [
      for (final r in await session.find(_km)) CarKm.fromJson(r.key, r.value),
    ];
    final kmIds = {for (final entry in km) entry.uuid};
    final months = <(int, YearMonth)>{
      for (final entry in km) (entry.carId, entry.month),
    };
    var addedKm = 0;
    for (final entry in plan.newKm) {
      final car = cars[entry.carUuid];
      if (car == null ||
          entry.month.isBefore(YearMonth.of(car.$2.bought)) ||
          !kmIds.add(entry.uuid) ||
          !months.add((car.$1, entry.month))) {
        continue;
      }
      await session.add(_km, entry.toKm(car.$1).toJson());
      addedKm++;
    }

    // Each set here by its uuid: its id and its car's.
    final tyres = <String, (int, int)>{};
    for (final r in await session.find(_tyres)) {
      final tyre = TyreSet.fromJson(r.key, r.value);
      tyres[tyre.uuid] = (r.key, tyre.carId);
    }
    var addedTyres = 0;
    for (final tyre in plan.newTyres) {
      final car = cars[tyre.carUuid];
      if (car == null || tyres.containsKey(tyre.uuid)) continue;
      final id = await session.add(_tyres, tyre.toTyre(car.$1).toJson());
      tyres[tyre.uuid] = (id, car.$1);
      addedTyres++;
    }

    final fittings = [
      for (final r in await session.find(_fittings))
        TyreFitting.fromJson(r.key, r.value),
    ];
    final fittingIds = {for (final fitting in fittings) fitting.uuid};
    final days = <(int, LocalDate)>{
      for (final fitting in fittings) (fitting.carId, fitting.date),
    };
    var addedFittings = 0;
    for (final fitting in plan.newFittings) {
      final car = cars[fitting.carUuid];
      final tyre = tyres[fitting.tyreUuid];
      if (car == null ||
          tyre == null ||
          tyre.$2 != car.$1 ||
          fitting.date.isBefore(car.$2.bought) ||
          !fittingIds.add(fitting.uuid) ||
          !days.add((car.$1, fitting.date))) {
        continue;
      }
      await session.add(_fittings, fitting.toFitting(car.$1, tyre.$1).toJson());
      addedFittings++;
    }

    final lists = _chartsByScope(await session.find(_charts));
    final chartIds = {
      for (final list in lists.values)
        for (final chart in list) chart.uuid,
    };
    final changed = <CarsScope>{};
    var addedCharts = 0;
    for (final item in plan.newCharts) {
      final scope = switch (item.carUuid) {
        final uuid? => switch (cars[uuid]) {
          (final id, _)? =>
            item.tyres ? CarsScope.tyres(id) : CarsScope.car(id),
          null => null,
        },
        null => const CarsScope.overview(),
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
        CarsChart.listToJson(lists[scope]!),
      );
    }

    final settings = plan.settings;
    if (settings != null &&
        await session.get(_settings, _settingsKey) == null) {
      await session.put(_settings, _settingsKey, settings.toJson());
    }
    return (
      cars: addedCars,
      km: addedKm,
      tyres: addedTyres,
      fittings: addedFittings,
      charts: addedCharts,
    );
  });

  /// Deletes everything Cars keeps: cars, kilometers, tyres, fittings,
  /// charts and the currency picked.
  Future<void> deleteAll() => _db.transaction((session) async {
    await session.deleteWhere(_cars);
    await session.deleteWhere(_km);
    await session.deleteWhere(_tyres);
    await session.deleteWhere(_fittings);
    await session.deleteWhere(_charts);
    await session.deleteWhere(_settings);
  });
}
