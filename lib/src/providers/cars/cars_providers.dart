import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/cars/car.dart';
import '../../models/cars/car_km.dart';
import '../../models/cars/cars_chart.dart';
import '../../models/cars/cars_math.dart';
import '../../models/cars/cars_settings.dart';
import '../../models/cars/tyre_fitting.dart';
import '../../models/cars/tyre_set.dart';
import '../../models/shared/finance_currency.dart';
import '../../repositories/cars/cars_repository.dart';
import '../shared/database_provider.dart';
import '../shared/today_providers.dart';

final carsRepositoryProvider = Provider<CarsRepository>(
  (ref) => CarsRepository(ref.watch(databaseProvider)),
);

/// Every car, in the order they were added.
final carsProvider = StreamProvider<List<Car>>(
  (ref) => ref.watch(carsRepositoryProvider).watchCars(),
);

/// Every month of km, by month.
final carKmProvider = StreamProvider<List<CarKm>>(
  (ref) => ref.watch(carsRepositoryProvider).watchKm(),
);

/// Every set of tyres, in the order they were added.
final carTyresProvider = StreamProvider<List<TyreSet>>(
  (ref) => ref.watch(carsRepositoryProvider).watchTyres(),
);

/// Every fitting, by date.
final carFittingsProvider = StreamProvider<List<TyreFitting>>(
  (ref) => ref.watch(carsRepositoryProvider).watchFittings(),
);

/// A screen's charts, in order.
final carsChartsProvider = StreamProvider.family<List<CarsChart>, CarsScope>(
  (ref, scope) => ref.watch(carsRepositoryProvider).watchCharts(scope),
);

/// Every screen's charts.
final allCarsChartsProvider = StreamProvider<Map<CarsScope, List<CarsChart>>>(
  (ref) => ref.watch(carsRepositoryProvider).watchAllCharts(),
);

/// The currency the user picked on the chip; null until they pick one.
final carsSettingsProvider = StreamProvider<CarsSettings?>(
  (ref) => ref.watch(carsRepositoryProvider).watchSettings(),
);

/// The currency Cars' totals are in: the one picked on the chip, until then
/// the currency of the car bought last, else EUR.
final carsCurrencyProvider = Provider<FinanceCurrency>((ref) {
  final picked = ref.watch(carsSettingsProvider).value?.currency;
  if (picked != null) return picked;
  final cars = ref.watch(carsProvider).value ?? const [];
  Car? latest;
  for (final car in cars) {
    if (latest == null || !car.bought.isBefore(latest.bought)) latest = car;
  }
  return latest?.currency ?? FinanceCurrency.eur;
});

/// Cars' cars with their kilometers, tyres and fittings, and the
/// overview's figures in the totals' currency; null while they load.
final carsFiguresProvider = Provider<CarsFigures?>((ref) {
  final cars = ref.watch(carsProvider).value;
  final km = ref.watch(carKmProvider).value;
  final tyres = ref.watch(carTyresProvider).value;
  final fittings = ref.watch(carFittingsProvider).value;
  final settings = ref.watch(carsSettingsProvider);
  if (cars == null ||
      km == null ||
      tyres == null ||
      fittings == null ||
      settings.isLoading) {
    return null;
  }
  return CarsFigures(
    currency: ref.watch(carsCurrencyProvider),
    today: ref.watch(todayProvider),
    work: carsWork(cars: cars, km: km, tyres: tyres, fittings: fittings),
  );
});
