import 'package:just_utilities/src/models/cars/car.dart';
import 'package:just_utilities/src/models/cars/car_km.dart';
import 'package:just_utilities/src/models/cars/cars_chart.dart';
import 'package:just_utilities/src/models/cars/cars_settings.dart';
import 'package:just_utilities/src/models/cars/tyre_fitting.dart';
import 'package:just_utilities/src/models/cars/tyre_set.dart';
import 'package:just_utilities/src/models/shared/ecb_conversion.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/shared/year_month.dart';
import 'package:just_utilities/src/repositories/cars/cars_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/utils/ids.dart';

// Made-up cars and figures; the user's own stay out of the repository.

/// The Volvo's 289,000 kr on Sunday 15 Mar 2026, at Friday 13 Mar's rate:
/// 0.0875 € a krona (1 € = 11.428571 kr), 25,287.50 €.
final volvoCost = EcbConversion(
  amount: 25287.5,
  rate: 0.0875,
  date: LocalDate.parse('2026-03-13'),
);

/// The Toyota's 12,500 € on 2 Sep 2021, at 10.2 kr a euro: 127,500 kr.
final toyotaCost = EcbConversion(
  amount: 127500,
  rate: 10.2,
  date: LocalDate.parse('2021-09-02'),
);

Car car(
  String name, {
  String plate = 'ABC 123',
  required String bought,
  required double cost,
  FinanceCurrency currency = FinanceCurrency.sek,
  required EcbConversion conversion,
}) => Car(
  uuid: newUuid(),
  name: name,
  plate: plate,
  bought: LocalDate.parse(bought),
  cost: cost,
  currency: currency,
  conversion: conversion,
);

CarKm carKm(int carId, String month, double km) =>
    CarKm(uuid: newUuid(), carId: carId, month: YearMonth.parse(month), km: km);

TyreSet tyreSet(
  int carId,
  TyreKind kind,
  String name, {
  String dimension = '205/55 R16',
  double earlierKm = 0,
}) => TyreSet(
  uuid: newUuid(),
  carId: carId,
  kind: kind,
  name: name,
  dimension: dimension,
  earlierKm: earlierKm,
);

TyreFitting fitting(
  int carId,
  int tyreId,
  String date, {
  double kmBefore = 0,
}) => TyreFitting(
  uuid: newUuid(),
  carId: carId,
  tyreId: tyreId,
  date: LocalDate.parse(date),
  kmBefore: kmBefore,
);

/// The Volvo's km of 2026, Mar – Nov: 12,100 km.
const volvoKm = <String, double>{
  '2026-03': 600,
  '2026-04': 1300,
  '2026-05': 1400,
  '2026-06': 1600,
  '2026-07': 1900,
  '2026-08': 1200,
  '2026-09': 1200,
  '2026-10': 1400,
  '2026-11': 1500,
};

/// Stores, in a new database (so the ids below are theirs):
///
/// - Volvo V60 (car 1, KJL 47P), bought 15 Mar 2026 for 289,000 kr
///   ([volvoCost]), with [volvoKm]; Nokian Hakkapeliitta R5 (tyre 1,
///   winter, 8,000 km before) fitted on the day it was bought (fitting 1),
///   Michelin Primacy 4 (tyre 2, summer) fitted 15 Apr 2026, the winter
///   tyres having done 500 km of April (fitting 2), and the winter tyres
///   again from 28 Oct 2026, the summer ones having done 1,000 km of
///   October (fitting 3). So the winter tyres have 8,000 + 600 + 500 + 400
///   + 1,500 = 11,000 km (1,900 this season), the summer ones 800 + 7,300
///   + 1,000 = 9,100 km.
/// - with [toyota], Toyota Yaris (car 2, DFT 803), bought 2 Sep 2021 for
///   12,500 € ([toyotaCost]), 400 km in Oct and 350 km in Nov 2026, and
///   Michelin CrossClimate 2 (tyre 3, all-year, 25,000 km before) fitted
///   the day it was bought (fitting 4): 25,750 km.
///
/// Then [charts] on their screens, and the totals' currency when given.
Future<void> Function(AppDatabase db) seedCars({
  bool toyota = true,
  Map<CarsScope, List<CarsChartKind>> charts = const {},
  FinanceCurrency? currency = FinanceCurrency.sek,
}) => (db) async {
  final repository = CarsRepository(db);
  final volvo = (await repository.saveCar(
    car(
      'Volvo V60',
      plate: 'KJL 47P',
      bought: '2026-03-15',
      cost: 289000,
      conversion: volvoCost,
    ),
  )).id!;
  for (final MapEntry(key: month, value: km) in volvoKm.entries) {
    await repository.saveKm(carKm(volvo, month, km));
  }
  final winter = (await repository.addTyre(
    tyreSet(volvo, TyreKind.winter, 'Nokian Hakkapeliitta R5', earlierKm: 8000),
  )).id!;
  final summer = (await repository.addTyre(
    tyreSet(volvo, TyreKind.summer, 'Michelin Primacy 4'),
  )).id!;
  await repository.saveFitting(fitting(volvo, winter, '2026-03-15'));
  await repository.saveFitting(
    fitting(volvo, summer, '2026-04-15', kmBefore: 500),
  );
  await repository.saveFitting(
    fitting(volvo, winter, '2026-10-28', kmBefore: 1000),
  );
  if (toyota) {
    final id = (await repository.saveCar(
      car(
        'Toyota Yaris',
        plate: 'DFT 803',
        bought: '2021-09-02',
        cost: 12500,
        currency: FinanceCurrency.eur,
        conversion: toyotaCost,
      ),
    )).id!;
    await repository.saveKm(carKm(id, '2026-10', 400));
    await repository.saveKm(carKm(id, '2026-11', 350));
    final allYear = (await repository.addTyre(
      tyreSet(
        id,
        TyreKind.allYear,
        'Michelin CrossClimate 2',
        dimension: '195/55 R16',
        earlierKm: 25000,
      ),
    )).id!;
    await repository.saveFitting(fitting(id, allYear, '2021-09-02'));
  }
  for (final MapEntry(key: scope, value: kinds) in charts.entries) {
    await repository.saveCharts(scope, [
      for (final kind in kinds) newCarsChart(kind),
    ]);
  }
  if (currency != null) {
    await repository.saveSettings(CarsSettings(currency: currency));
  }
};
