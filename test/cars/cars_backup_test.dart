import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/cars/car.dart';
import 'package:just_utilities/src/models/cars/cars_backup.dart';
import 'package:just_utilities/src/models/cars/cars_chart.dart';
import 'package:just_utilities/src/models/shared/backup_file.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/providers/shared/database_provider.dart';
import 'package:just_utilities/src/providers/shared/formats_providers.dart';
import 'package:just_utilities/src/providers/shared/utilities_providers.dart';
import 'package:just_utilities/src/repositories/cars/cars_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';
import 'package:just_utilities/src/services/migrations/migrations.dart';

import '../support/cars_seed.dart';

Future<AppDatabase> openDevice(String name) async {
  final db = await MemoryDatabases().open(name);
  addTearDown(db.close);
  return db;
}

/// The laptop: [seedCars] with an overview chart and one on the Volvo's
/// Tyres tab.
Future<CarsRepository> laptop() async {
  final db = await openDevice('laptop.db');
  await seedCars(
    charts: {
      const CarsScope.overview(): [CarsChartKind.kmPerMonth],
      const CarsScope.tyres(1): [CarsChartKind.kmPerTyreSet],
    },
  )(db);
  return CarsRepository(db);
}

/// [stores] through JSON, as in a file.
Map<String, List<BackupRecord>> throughJson(
  Map<String, List<BackupRecord>> stores,
) => BackupFile.fromJson(
  jsonDecode(
    jsonEncode(
      BackupFile(
        exportedAt: null,
        stores: stores,
      ).toJson(version: schemaVersion),
    ),
  ) as Map<String, Object?>,
).stores;

Future<CarsImport> plan(CarsRepository from, CarsRepository into) async =>
    CarsImport.plan(
      CarsBackup.fromStores(
        throughJson(CarsBackup.storesOf(await from.data())),
      ),
      await into.data(),
    );

/// The Cars stores of a [seedCars] device, with [change] made to the value
/// of the first record of [store] that [which] picks.
Future<Map<String, List<BackupRecord>>> changed(
  String store,
  bool Function(Map<String, Object?> value) which,
  void Function(Map<String, Object?> value) change,
) async {
  final db = await openDevice('other.db');
  await seedCars()(db);
  final stores = throughJson(
    CarsBackup.storesOf(await CarsRepository(db).data()),
  );
  change(stores[store]!.firstWhere((record) => which(record.value)).value);
  return stores;
}

void main() {
  test('an export holds the Cars stores record for record, as the database '
      'keeps them', () async {
    final db = await openDevice('laptop.db');
    await seedCars(
      charts: {
        const CarsScope.car(1): [CarsChartKind.kmPerYear],
      },
    )(db);
    final stores = CarsBackup.storesOf(await CarsRepository(db).data());
    for (final name in [
      CarsBackup.carsStore,
      CarsBackup.kmStore,
      CarsBackup.tyresStore,
      CarsBackup.fittingsStore,
    ]) {
      final raw = await db.find(Collection<int>(name));
      expect(
        {for (final record in stores[name]!) record.key: record.value},
        {for (final record in raw) record.key: record.value},
        reason: name,
      );
    }
    final charts = await db.find(
      const Collection<String>(CarsBackup.chartsStore),
    );
    expect(
      {
        for (final record in stores[CarsBackup.chartsStore]!)
          record.key: record.value,
      },
      {for (final record in charts) record.key: record.value},
    );
    expect(stores[CarsBackup.settingsStore]!.single.value, {'currency': 'SEK'});
  });

  test(
    'an import into an empty device adds everything under new ids, each '
    'set and fitting with its car, and adds nothing the second time',
    () async {
      final from = await laptop();
      final phone = CarsRepository(await openDevice('phone.db'));
      // The phone has a car of its own first, so the ids differ.
      await phone.saveCar(
        car(
          'Saab 9-3',
          bought: '2020-01-10',
          cost: 50000,
          conversion: volvoCost,
        ),
      );
      final first = await plan(from, phone);
      expect(
        [for (final car in first.newCars) car.name],
        ['Volvo V60', 'Toyota Yaris'],
      );
      expect(first.newKm, hasLength(11));
      expect(first.newTyres, hasLength(3));
      expect(first.newFittings, hasLength(4));
      expect(first.newCharts, hasLength(2));
      expect(first.settings?.currency, FinanceCurrency.sek);
      final added = await phone.importBackup(first);
      expect(added, (cars: 2, km: 11, tyres: 3, fittings: 4, charts: 2));

      final data = await phone.data();
      final volvo = data.cars.firstWhere((car) => car.name == 'Volvo V60');
      expect(volvo.id, 2);
      final winter = data.tyres.firstWhere(
        (tyre) => tyre.name == 'Nokian Hakkapeliitta R5',
      );
      expect(winter.carId, 2);
      expect(
        [
          for (final fitting in data.fittings)
            if (fitting.carId == 2) (fitting.date.toString(), fitting.kmBefore),
        ],
        [('2026-03-15', 0), ('2026-04-15', 500), ('2026-10-28', 1000)],
      );
      expect(
        data.fittings
            .firstWhere((f) => f.date.toString() == '2026-10-28')
            .tyreId,
        winter.id,
      );
      expect(data.charts.keys, {
        const CarsScope.overview(),
        CarsScope.tyres(volvo.id!),
      });

      final second = await plan(from, phone);
      expect(second.isEmpty, isTrue);
      expect(second.carsHere, 2);
      expect(second.kmHere, 11);
      expect(second.tyresHere, 3);
      expect(second.fittingsHere, 4);
      expect(second.chartsHere, 2);
      expect(await phone.importBackup(second), (
        cars: 0,
        km: 0,
        tyres: 0,
        fittings: 0,
        charts: 0,
      ));
    },
  );

  test('a month or a day its car has here, a date before it was bought here '
      'and a kind its screen shows are left out', () async {
    final from = await laptop();
    final phone = CarsRepository(await openDevice('phone.db'));
    await phone.importBackup(await plan(from, phone));
    final data = await phone.data();
    final volvo = data.cars.firstWhere((car) => car.name == 'Volvo V60');
    final toyota = data.cars.firstWhere((car) => car.name == 'Toyota Yaris');
    final summer = data.tyres.firstWhere(
      (tyre) => tyre.name == 'Michelin Primacy 4',
    );

    // On the phone the Volvo was bought on 1 Apr, without March's km.
    await phone.deleteKm(
      data.km
          .firstWhere(
            (entry) =>
                entry.carId == volvo.id && entry.month.toString() == '2026-03',
          )
          .id!,
    );
    await phone.saveCar(
      Car(
        id: volvo.id,
        uuid: volvo.uuid,
        name: volvo.name,
        plate: volvo.plate,
        bought: LocalDate.parse('2026-04-01'),
        cost: volvo.cost,
        currency: volvo.currency,
        conversion: volvo.conversion,
      ),
    );
    // Each device has a month, a fitting and a chart the other lacks.
    await from.saveKm(carKm(2, '2026-09', 500));
    await phone.saveKm(carKm(toyota.id!, '2026-09', 450));
    await from.saveFitting(fitting(1, 2, '2026-11-01'));
    await phone.saveFitting(fitting(volvo.id!, summer.id!, '2026-11-01'));
    for (final device in [from, phone]) {
      final charts = (await device.data()).charts[const CarsScope.overview()]!;
      await device.saveCharts(const CarsScope.overview(), [
        ...charts,
        newCarsChart(CarsChartKind.kmByCar),
      ]);
    }

    final result = await plan(from, phone);
    expect(
      [
        for (final (entry, why) in result.kmLeftOut)
          (entry.month.toString(), why),
      ],
      [('2026-03', CarsLeftOut.beforeBought), ('2026-09', CarsLeftOut.taken)],
    );
    expect(
      [
        for (final (fitting, why) in result.fittingsLeftOut)
          (fitting.date.toString(), why),
      ],
      [('2026-11-01', CarsLeftOut.taken)],
    );
    expect(
      [for (final item in result.chartsLeftOut) item.chart.kind],
      [CarsChartKind.kmByCar],
    );
    expect(result.isEmpty, isTrue);
  });

  test('km with one decimal are read as they are', () async {
    final stores = await changed(
      CarsBackup.kmStore,
      (value) => value['month'] == '2026-04',
      (value) => value['km'] = 1300.5,
    );
    stores[CarsBackup.tyresStore]!.first.value['earlierKm'] = 8000.5;
    stores[CarsBackup.fittingsStore]!
            .firstWhere((record) => record.value['date'] == '2026-04-15')
            .value['kmBefore'] =
        500.3;
    final backup = CarsBackup.fromStores(throughJson(stores));
    expect(
      backup.km.firstWhere((entry) => entry.month.toString() == '2026-04').km,
      1300.5,
    );
    expect(backup.tyres.first.earlierKm, 8000.5);
    expect(
      backup.fittings
          .firstWhere(
            (fitting) => fitting.date == LocalDate.parse('2026-04-15'),
          )
          .kmBefore,
      500.3,
    );
  });

  test('reading is strict: anything the database would not keep makes the '
      'file damaged', () async {
    Future<void> expectDamaged(Map<String, List<BackupRecord>> stores) async =>
        expect(
          () => CarsBackup.fromStores(stores),
          throwsA(isA<BackupException>()),
        );

    // A month before its car was bought.
    await expectDamaged(
      await changed(
        CarsBackup.kmStore,
        (value) => value['month'] == '2026-03',
        (value) => value['month'] = '2026-02',
      ),
    );
    // A month its car has twice.
    await expectDamaged(
      await changed(
        CarsBackup.kmStore,
        (value) => value['month'] == '2026-04',
        (value) => value['month'] = '2026-05',
      ),
    );
    // Km with more than one decimal.
    await expectDamaged(
      await changed(
        CarsBackup.kmStore,
        (value) => value['month'] == '2026-04',
        (value) => value['km'] = 1300.55,
      ),
    );
    // A fitting of another car's tyres.
    await expectDamaged(
      await changed(
        CarsBackup.fittingsStore,
        (value) => value['date'] == '2026-04-15',
        (value) => value['tyreId'] = 3,
      ),
    );
    // A fitting before its car was bought.
    await expectDamaged(
      await changed(
        CarsBackup.fittingsStore,
        (value) => value['date'] == '2026-03-15',
        (value) => value['date'] = '2026-03-14',
      ),
    );
    // A cost without its conversion.
    await expectDamaged(
      await changed(
        CarsBackup.carsStore,
        (value) => value['name'] == 'Volvo V60',
        (value) => value.remove('converted'),
      ),
    );
    // A set of an unknown kind.
    await expectDamaged(
      await changed(
        CarsBackup.tyresStore,
        (value) => value['kind'] == 'summer',
        (value) => value['kind'] = 'spring',
      ),
    );

    // A kilometer chart on a Tyres tab.
    final db = await openDevice('charts.db');
    await seedCars()(db);
    final stores = throughJson(
      CarsBackup.storesOf(await CarsRepository(db).data()),
    );
    stores[CarsBackup.chartsStore] = [
      BackupRecord(
        'tyres:1',
        CarsChart.listToJson([newCarsChart(CarsChartKind.kmPerMonth)]),
      ),
    ];
    await expectDamaged(stores);
    // Km by car on a car's Kilometers tab.
    stores[CarsBackup.chartsStore] = [
      BackupRecord(
        'car:1',
        CarsChart.listToJson([newCarsChart(CarsChartKind.kmByCar)]),
      ),
    ];
    await expectDamaged(stores);
  });

  test("the Cars section says what an import adds, what's here and what's "
      'left out', () async {
    final from = await laptop();
    final db = await openDevice('phone.db');
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        numberLocaleProvider.overrideWithValue('en_US'),
      ],
    );
    addTearDown(container.dispose);
    final section = container
        .read(backupSectionsProvider)
        .firstWhere((section) => section.key == 'cars');
    final stores = throughJson(CarsBackup.storesOf(await from.data()));
    final import = await section.plan(stores);
    expect(import.adds, [
      '2 cars: Volvo V60, Toyota Yaris',
      '11 months of km, Mar 2026 – Nov 2026',
      '3 tyre sets: Nokian Hakkapeliitta R5, Michelin Primacy 4, Michelin '
          'CrossClimate 2',
      '4 fittings, Sep 2021 – Oct 2026',
      "2 charts: Km per month on the overview, Km per tyre set on Volvo V60's "
          'Tyres tab',
    ]);
    expect(import.alreadyHere, isEmpty);
    expect(import.leftOut, isEmpty);
    expect(await import.apply(), [
      '2 cars',
      '11 months of km',
      '3 tyre sets',
      '4 fittings',
      '2 charts',
    ]);
    final again = await section.plan(stores);
    expect(again.isEmpty, isTrue);
    expect(again.alreadyHere, [
      '2 cars',
      '11 months of km',
      '3 tyre sets',
      '4 fittings',
      '2 charts',
    ]);
  });
}
