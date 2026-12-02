import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/cars/cars_chart.dart';
import 'package:just_utilities/src/models/cars/cars_settings.dart';
import 'package:just_utilities/src/models/cars/tyre_set.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/repositories/cars/cars_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';

import '../support/cars_seed.dart';

Future<AppDatabase> openDevice() async {
  final db = await MemoryDatabases().open('device.db');
  addTearDown(db.close);
  return db;
}

void main() {
  test('everything is read back: months by month, sets in the order they '
      'were added, fittings by date, a cost with its conversion', () async {
    final db = await openDevice();
    await seedCars(
      charts: {
        const CarsScope.overview(): [CarsChartKind.kmPerMonth],
        const CarsScope.tyres(1): [CarsChartKind.kmPerTyreSet],
      },
    )(db);
    final data = await CarsRepository(db).data();
    expect(
      [for (final car in data.cars) (car.id, car.name, car.plate)],
      [(1, 'Volvo V60', 'KJL 47P'), (2, 'Toyota Yaris', 'DFT 803')],
    );
    expect(data.cars.first.conversion, volvoCost);
    expect(data.cars.first.costIn(FinanceCurrency.eur), 25287.5);
    expect(data.cars.last.costIn(FinanceCurrency.sek), 127500);
    expect(
      [for (final entry in data.km) entry.month.toString()],
      orderedEquals(
        [...data.km.map((entry) => entry.month.toString())]..sort(),
      ),
    );
    expect(data.km, hasLength(11));
    expect(
      [for (final tyre in data.tyres) (tyre.id, tyre.kind, tyre.earlierKm)],
      [
        (1, TyreKind.winter, 8000),
        (2, TyreKind.summer, 0),
        (3, TyreKind.allYear, 25000),
      ],
    );
    expect(
      [for (final fitting in data.fittings) fitting.date.toString()],
      ['2021-09-02', '2026-03-15', '2026-04-15', '2026-10-28'],
    );
    expect(data.fittings[2].kmBefore, 500);
    expect(data.charts.keys, {
      const CarsScope.overview(),
      const CarsScope.tyres(1),
    });
    expect(data.settings, const CarsSettings(currency: FinanceCurrency.sek));
  });

  test(
    'a new set can come with its first fitting, made for its new id',
    () async {
      final db = await openDevice();
      await seedCars(toyota: false)(db);
      final repository = CarsRepository(db);
      final added = await repository.addTyre(
        tyreSet(1, TyreKind.summer, 'Michelin Primacy 5'),
        fitting: (id) => fitting(1, id, '2026-11-20', kmBefore: 900),
      );
      final data = await repository.data();
      expect(added.id, 3);
      expect(data.fittings.last.tyreId, 3);
      expect(data.fittings.last.kmBefore, 900);
    },
  );

  test('deleting a set deletes its fittings; deleting a car deletes its '
      'km, sets, fittings and charts, so a new car given its id starts '
      'empty', () async {
    final db = await openDevice();
    await seedCars(
      charts: {
        const CarsScope.car(1): [CarsChartKind.kmPerMonth],
        const CarsScope.tyres(1): [CarsChartKind.tyreTimeline],
        const CarsScope.car(2): [CarsChartKind.totalKm],
      },
    )(db);
    final repository = CarsRepository(db);
    await repository.deleteTyre(2);
    var data = await repository.data();
    expect([for (final tyre in data.tyres) tyre.id], [1, 3]);
    expect(
      [for (final fitting in data.fittings) fitting.date.toString()],
      ['2021-09-02', '2026-03-15', '2026-10-28'],
    );

    await repository.deleteCar(1);
    data = await repository.data();
    expect([for (final car in data.cars) car.id], [2]);
    expect(data.km.every((entry) => entry.carId == 2), isTrue);
    expect([for (final tyre in data.tyres) tyre.id], [3]);
    expect(data.fittings, hasLength(1));
    expect(data.charts.keys, {const CarsScope.car(2)});

    final again = await repository.saveCar(
      car('Saab 9-3', bought: '2026-01-10', cost: 50000, conversion: volvoCost),
    );
    data = await repository.data();
    expect(data.km.where((entry) => entry.carId == again.id), isEmpty);
    expect(data.charts.containsKey(CarsScope.car(again.id!)), isFalse);
  });

  test('deleting everything empties every Cars store', () async {
    final db = await openDevice();
    await seedCars(
      charts: {
        const CarsScope.overview(): [CarsChartKind.kmByCar],
      },
    )(db);
    final repository = CarsRepository(db);
    await repository.deleteAll();
    final data = await repository.data();
    expect(data.cars, isEmpty);
    expect(data.km, isEmpty);
    expect(data.tyres, isEmpty);
    expect(data.fittings, isEmpty);
    expect(data.charts, isEmpty);
    expect(data.settings, isNull);
  });
}
