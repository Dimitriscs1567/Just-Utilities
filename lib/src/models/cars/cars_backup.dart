import '../shared/backup_file.dart';
import '../shared/backup_json.dart';
import '../shared/chart_period.dart';
import '../shared/ecb_conversion.dart';
import '../shared/finance_currency.dart';
import '../shared/local_date.dart';
import '../shared/year_month.dart';
import 'car.dart';
import 'car_km.dart';
import 'cars_chart.dart';
import 'cars_settings.dart';
import 'tyre_fitting.dart';
import 'tyre_set.dart';

/// Everything Cars keeps for the user at one moment: what a backup holds.
class CarsData {
  const CarsData({
    required this.cars,
    required this.km,
    required this.tyres,
    required this.fittings,
    required this.charts,
    required this.settings,
  });

  /// In the order they were added.
  final List<Car> cars;

  /// By month.
  final List<CarKm> km;

  /// In the order they were added.
  final List<TyreSet> tyres;

  /// By date.
  final List<TyreFitting> fittings;

  /// Each screen's charts, in order.
  final Map<CarsScope, List<CarsChart>> charts;

  /// Null until the user picks a currency on the chip.
  final CarsSettings? settings;
}

/// A month's km in a backup, whose car is named by its uuid.
class BackupCarKm {
  const BackupCarKm({
    required this.uuid,
    required this.carUuid,
    required this.month,
    required this.km,
  });

  final String uuid;
  final String carUuid;
  final YearMonth month;
  final double km;

  /// The entry on this device, where its car is [carId].
  CarKm toKm(int carId) =>
      CarKm(uuid: uuid, carId: carId, month: month, km: km);
}

/// A set of tyres in a backup, whose car is named by its uuid.
class BackupTyreSet {
  const BackupTyreSet({
    required this.uuid,
    required this.carUuid,
    required this.kind,
    required this.name,
    required this.dimension,
    required this.earlierKm,
  });

  final String uuid;
  final String carUuid;
  final TyreKind kind;
  final String name;
  final String dimension;
  final double earlierKm;

  /// The set on this device, where its car is [carId].
  TyreSet toTyre(int carId) => TyreSet(
    uuid: uuid,
    carId: carId,
    kind: kind,
    name: name,
    dimension: dimension,
    earlierKm: earlierKm,
  );
}

/// A fitting in a backup, whose car and set of tyres are named by their
/// uuids.
class BackupFitting {
  const BackupFitting({
    required this.uuid,
    required this.carUuid,
    required this.tyreUuid,
    required this.date,
    required this.kmBefore,
  });

  final String uuid;
  final String carUuid;
  final String tyreUuid;
  final LocalDate date;
  final double kmBefore;

  /// The fitting on this device, where its car is [carId] and its set
  /// [tyreId].
  TyreFitting toFitting(int carId, int tyreId) => TyreFitting(
    uuid: uuid,
    carId: carId,
    tyreId: tyreId,
    date: date,
    kmBefore: kmBefore,
  );
}

/// A chart in a backup: on the overview ([carUuid] null), or on a car's
/// Kilometers tab or its Tyres tab ([tyres]).
class BackupCarsChart {
  const BackupCarsChart({
    required this.carUuid,
    required this.tyres,
    required this.chart,
  });

  final String? carUuid;
  final bool tyres;
  final CarsChart chart;
}

/// What a backup's Cars stores hold, with each entry, set, fitting and
/// chart naming its car (and set) by uuid, the same on every device,
/// instead of by the id it has on the device the backup came from.
class CarsBackup {
  const CarsBackup({
    required this.cars,
    required this.km,
    required this.tyres,
    required this.fittings,
    required this.charts,
    required this.settings,
  });

  /// Reads the Cars stores of a backup ([stores], in the current version):
  /// the database's records, whose car and set ids are the ids of the
  /// file's own. Throws [BackupException] when they aren't what the
  /// database keeps: a month before its car was bought or one its car has
  /// twice, km with more than one decimal (or below 0), a fitting before
  /// its car was bought, on a day its car has
  /// another, or of another car's tyres, a chart of no screen or of
  /// another tab's kinds. A uuid that comes twice is taken once.
  factory CarsBackup.fromStores(Map<String, List<BackupRecord>> stores) {
    final carUuids = <int, String>{};
    final cars = <String, Car>{};
    for (final record in stores[carsStore] ?? const <BackupRecord>[]) {
      final value = record.value;
      final car = Car(
        uuid: readString(value, 'uuid'),
        name: readString(value, 'name'),
        plate: readString(value, 'plate'),
        bought: readDate(value, 'bought'),
        cost: readPositive(value, 'cost'),
        currency: FinanceCurrency.fromCode(value['currency']) ?? damaged(),
        conversion: EcbConversion(
          amount: readPositive(value, 'converted'),
          rate: readPositive(value, 'rate'),
          date: readDate(value, 'rateDate'),
        ),
      );
      carUuids[intKeyOf(record)] = car.uuid;
      cars.putIfAbsent(car.uuid, () => car);
    }
    Car carOf(Object? id) => switch (id) {
      final int id => cars[carUuids[id] ?? damaged()]!,
      _ => damaged(),
    };

    final km = <String, BackupCarKm>{};
    final months = <(String, YearMonth)>{};
    for (final record in stores[kmStore] ?? const <BackupRecord>[]) {
      intKeyOf(record);
      final value = record.value;
      final car = carOf(value['carId']);
      final entry = BackupCarKm(
        uuid: readString(value, 'uuid'),
        carUuid: car.uuid,
        month: readMonth(value, 'month'),
        km: readOneDecimal(value, 'km'),
      );
      if (km.containsKey(entry.uuid)) continue;
      if (entry.month.isBefore(YearMonth.of(car.bought)) ||
          !months.add((car.uuid, entry.month))) {
        damaged();
      }
      km[entry.uuid] = entry;
    }

    // Each set of the file by its id there: its uuid and its car's.
    final tyreIds = <int, BackupTyreSet>{};
    final tyres = <String, BackupTyreSet>{};
    for (final record in stores[tyresStore] ?? const <BackupRecord>[]) {
      final value = record.value;
      final car = carOf(value['carId']);
      final tyre = BackupTyreSet(
        uuid: readString(value, 'uuid'),
        carUuid: car.uuid,
        kind: readNamed(TyreKind.values, value['kind']),
        name: readString(value, 'name'),
        dimension: readString(value, 'dimension'),
        earlierKm: readOneDecimal(value, 'earlierKm'),
      );
      tyreIds[intKeyOf(record)] = tyres.putIfAbsent(tyre.uuid, () => tyre);
    }

    final fittings = <String, BackupFitting>{};
    final days = <(String, LocalDate)>{};
    for (final record in stores[fittingsStore] ?? const <BackupRecord>[]) {
      intKeyOf(record);
      final value = record.value;
      final car = carOf(value['carId']);
      final tyre = switch (value['tyreId']) {
        final int id => tyreIds[id] ?? damaged(),
        _ => damaged(),
      };
      if (tyre.carUuid != car.uuid) damaged();
      final fitting = BackupFitting(
        uuid: readString(value, 'uuid'),
        carUuid: car.uuid,
        tyreUuid: tyre.uuid,
        date: readDate(value, 'date'),
        kmBefore: readOneDecimal(value, 'kmBefore'),
      );
      if (fittings.containsKey(fitting.uuid)) continue;
      if (fitting.date.isBefore(car.bought) ||
          !days.add((car.uuid, fitting.date))) {
        damaged();
      }
      fittings[fitting.uuid] = fitting;
    }

    // A screen's record is keyed `overview`, `car:<id>` or `tyres:<id>`
    // (the file's ids).
    final screens = <CarsScope, Map<String, Object?>>{};
    for (final record in stores[chartsStore] ?? const <BackupRecord>[]) {
      final scope = switch (record.key) {
        final String key => CarsScope.fromKey(key),
        _ => null,
      };
      if (scope == null ||
          (scope.carId != null && !carUuids.containsKey(scope.carId))) {
        damaged();
      }
      screens[scope] = record.value;
    }
    final charts = <String, BackupCarsChart>{};
    for (final scope in [
      const CarsScope.overview(),
      for (final id in [...carUuids.keys]..sort()) ...[
        CarsScope.car(id),
        CarsScope.tyres(id),
      ],
    ]) {
      final screen = screens[scope];
      if (screen == null) continue;
      final carUuid = switch (scope.carId) {
        final id? => carUuids[id]!,
        null => null,
      };
      for (final element in readList(screen, 'charts')) {
        final item = readMap(element);
        final chart = CarsChart(
          readNamed(CarsChartKind.values, item['kind']),
          uuid: readString(item, 'uuid'),
          period: readNamed(ChartPeriod.values, item['period']),
        );
        if (!chart.kind.shownOn(scope)) damaged();
        charts.putIfAbsent(
          chart.uuid,
          () => BackupCarsChart(
            carUuid: carUuid,
            tyres: scope.tyres,
            chart: chart,
          ),
        );
      }
    }

    CarsSettings? settings;
    for (final record in stores[settingsStore] ?? const <BackupRecord>[]) {
      if (record.key != settingsKey) damaged();
      settings = CarsSettings(
        currency:
            FinanceCurrency.fromCode(record.value['currency']) ?? damaged(),
      );
    }
    return CarsBackup(
      cars: [...cars.values],
      km: [...km.values]..sort((a, b) => a.month.compareTo(b.month)),
      tyres: [...tyres.values],
      fittings: [...fittings.values]..sort((a, b) => a.date.compareTo(b.date)),
      charts: [...charts.values],
      settings: settings,
    );
  }

  /// The database's stores that hold Cars' data for the user, which a
  /// backup carries.
  static const carsStore = 'cars';
  static const kmStore = 'carKm';
  static const tyresStore = 'carTyres';
  static const fittingsStore = 'carFittings';
  static const chartsStore = 'carsCharts';
  static const settingsStore = 'carsSettings';

  /// The key of the settings' one record.
  static const settingsKey = 'settings';

  /// [data]'s records in the Cars stores, keyed and saved exactly as the
  /// database keeps them, for an export. Only what reads back: the months
  /// and sets of the cars that are there, fittings of those sets, charts of
  /// screens that are there.
  static Map<String, List<BackupRecord>> storesOf(CarsData data) {
    final carIds = {for (final car in data.cars) car.id};
    final tyres = {
      for (final tyre in data.tyres)
        if (carIds.contains(tyre.carId)) tyre.id: tyre,
    };
    return {
      carsStore: [
        for (final car in data.cars) BackupRecord(car.id!, car.toJson()),
      ],
      kmStore: [
        for (final entry in data.km)
          if (carIds.contains(entry.carId))
            BackupRecord(entry.id!, entry.toJson()),
      ],
      tyresStore: [
        for (final tyre in tyres.values) BackupRecord(tyre.id!, tyre.toJson()),
      ],
      fittingsStore: [
        for (final fitting in data.fittings)
          if (tyres[fitting.tyreId]?.carId == fitting.carId)
            BackupRecord(fitting.id!, fitting.toJson()),
      ],
      chartsStore: [
        for (final scope in [
          const CarsScope.overview(),
          for (final car in data.cars) ...[
            CarsScope.car(car.id!),
            CarsScope.tyres(car.id!),
          ],
        ])
          if (data.charts[scope] case final charts?)
            BackupRecord(scope.key, CarsChart.listToJson(charts)),
      ],
      settingsStore: [
        if (data.settings case final settings?)
          BackupRecord(settingsKey, settings.toJson()),
      ],
    };
  }

  /// Without ids, which belong to a device.
  final List<Car> cars;

  /// By month.
  final List<BackupCarKm> km;

  /// In the file's order.
  final List<BackupTyreSet> tyres;

  /// By date.
  final List<BackupFitting> fittings;

  /// The overview's charts first, then each car's, each screen in order.
  final List<BackupCarsChart> charts;

  /// Null when the user hadn't picked a currency.
  final CarsSettings? settings;
}

/// Why a month's km or a fitting in a backup is left out.
enum CarsLeftOut {
  /// Its car has another for that month (or day) here.
  taken,

  /// It's before its car was bought, as the car is here.
  beforeBought,
}

/// What importing a backup would add to this device and what it leaves.
/// Cars, months of km, sets of tyres, fittings and charts are matched by
/// uuid, and anything this device doesn't have is added; nothing here is
/// removed or changed. Left out: a month's km whose car has another for
/// that month here, a fitting whose car has another that day here, either
/// one before its car was bought as the car is here, and a chart whose
/// screen already shows its kind. The backup's currency is taken only when
/// this device hasn't picked one.
class CarsImport {
  const CarsImport({
    required this.newCars,
    required this.carsHere,
    required this.newKm,
    required this.kmHere,
    required this.kmLeftOut,
    required this.newTyres,
    required this.tyresHere,
    required this.newFittings,
    required this.fittingsHere,
    required this.fittingsLeftOut,
    required this.newCharts,
    required this.chartsHere,
    required this.chartsLeftOut,
    required this.settings,
    required this.localCars,
    required this.backupCars,
  });

  /// Works out what importing [backup] into [here] would do.
  factory CarsImport.plan(CarsBackup backup, CarsData here) {
    final localCars = {for (final car in here.cars) car.uuid: car};
    final backupCars = {for (final car in backup.cars) car.uuid: car};
    final uuidOf = {for (final car in here.cars) car.id: car.uuid};
    Car car(String uuid) => localCars[uuid] ?? backupCars[uuid]!;

    final kmIds = {for (final entry in here.km) entry.uuid};
    final months = <(String, YearMonth)>{
      for (final entry in here.km)
        if (uuidOf[entry.carId] case final uuid?) (uuid, entry.month),
    };
    final newKm = <BackupCarKm>[];
    final kmLeftOut = <(BackupCarKm, CarsLeftOut)>[];
    var kmHere = 0;
    for (final entry in backup.km) {
      if (kmIds.contains(entry.uuid)) {
        kmHere++;
      } else if (entry.month.isBefore(
        YearMonth.of(car(entry.carUuid).bought),
      )) {
        kmLeftOut.add((entry, CarsLeftOut.beforeBought));
      } else if (!months.add((entry.carUuid, entry.month))) {
        kmLeftOut.add((entry, CarsLeftOut.taken));
      } else {
        newKm.add(entry);
      }
    }

    final tyreIds = {for (final tyre in here.tyres) tyre.uuid};
    final newTyres = [
      for (final tyre in backup.tyres)
        if (!tyreIds.contains(tyre.uuid)) tyre,
    ];

    final fittingIds = {for (final fitting in here.fittings) fitting.uuid};
    final days = <(String, LocalDate)>{
      for (final fitting in here.fittings)
        if (uuidOf[fitting.carId] case final uuid?) (uuid, fitting.date),
    };
    final newFittings = <BackupFitting>[];
    final fittingsLeftOut = <(BackupFitting, CarsLeftOut)>[];
    var fittingsHere = 0;
    for (final fitting in backup.fittings) {
      if (fittingIds.contains(fitting.uuid)) {
        fittingsHere++;
      } else if (fitting.date.isBefore(car(fitting.carUuid).bought)) {
        fittingsLeftOut.add((fitting, CarsLeftOut.beforeBought));
      } else if (!days.add((fitting.carUuid, fitting.date))) {
        fittingsLeftOut.add((fitting, CarsLeftOut.taken));
      } else {
        newFittings.add(fitting);
      }
    }

    // Each screen here by its car's uuid (null: the overview) and tab,
    // with the kinds it shows.
    final chartIds = <String>{};
    final kinds = <(String?, bool), Set<CarsChartKind>>{};
    for (final MapEntry(key: scope, value: charts) in here.charts.entries) {
      final carId = scope.carId;
      final place = carId == null ? null : uuidOf[carId];
      if (carId != null && place == null) continue;
      for (final chart in charts) {
        chartIds.add(chart.uuid);
        kinds.putIfAbsent((place, scope.tyres), () => {}).add(chart.kind);
      }
    }
    final newCharts = <BackupCarsChart>[];
    final chartsLeftOut = <BackupCarsChart>[];
    var chartsHere = 0;
    for (final item in backup.charts) {
      if (chartIds.contains(item.chart.uuid)) {
        chartsHere++;
      } else if (kinds
          .putIfAbsent((item.carUuid, item.tyres), () => {})
          .add(item.chart.kind)) {
        newCharts.add(item);
      } else {
        chartsLeftOut.add(item);
      }
    }

    final newCars = [
      for (final car in backup.cars)
        if (!localCars.containsKey(car.uuid)) car,
    ];
    return CarsImport(
      newCars: newCars,
      carsHere: backup.cars.length - newCars.length,
      newKm: newKm,
      kmHere: kmHere,
      kmLeftOut: kmLeftOut,
      newTyres: newTyres,
      tyresHere: backup.tyres.length - newTyres.length,
      newFittings: newFittings,
      fittingsHere: fittingsHere,
      fittingsLeftOut: fittingsLeftOut,
      newCharts: newCharts,
      chartsHere: chartsHere,
      chartsLeftOut: chartsLeftOut,
      settings: here.settings == null ? backup.settings : null,
      localCars: localCars,
      backupCars: backupCars,
    );
  }

  /// Cars this device doesn't have (by uuid), to add.
  final List<Car> newCars;

  /// The backup's cars this device has already.
  final int carsHere;
  final List<BackupCarKm> newKm;
  final int kmHere;

  /// Months of km left out, and why.
  final List<(BackupCarKm, CarsLeftOut)> kmLeftOut;
  final List<BackupTyreSet> newTyres;
  final int tyresHere;
  final List<BackupFitting> newFittings;
  final int fittingsHere;

  /// Fittings left out, and why.
  final List<(BackupFitting, CarsLeftOut)> fittingsLeftOut;

  /// Charts to add at the end of their screens.
  final List<BackupCarsChart> newCharts;
  final int chartsHere;

  /// Charts whose screen already shows their kind.
  final List<BackupCarsChart> chartsLeftOut;

  /// The currency to take, when this device hasn't picked one.
  final CarsSettings? settings;

  /// This device's cars, by uuid.
  final Map<String, Car> localCars;

  /// The backup's cars, by uuid.
  final Map<String, Car> backupCars;

  /// The car [uuid] names, here or in the backup.
  Car car(String uuid) => localCars[uuid] ?? backupCars[uuid]!;

  /// Whether there's nothing to add (a currency alone isn't imported).
  bool get isEmpty =>
      newCars.isEmpty &&
      newKm.isEmpty &&
      newTyres.isEmpty &&
      newFittings.isEmpty &&
      newCharts.isEmpty;
}

/// What an import added.
typedef ImportedCars = ({
  int cars,
  int km,
  int tyres,
  int fittings,
  int charts,
});
