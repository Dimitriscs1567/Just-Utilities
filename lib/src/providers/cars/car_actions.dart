import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/cars/car.dart';
import '../../models/cars/car_km.dart';
import '../../models/cars/cars_chart.dart';
import '../../models/cars/cars_settings.dart';
import '../../models/cars/tyre_fitting.dart';
import '../../models/cars/tyre_set.dart';
import '../../models/shared/finance_currency.dart';
import '../../repositories/cars/cars_repository.dart';
import 'cars_providers.dart';

final carActionsProvider = Provider<CarActions>(CarActions.new);

/// What the Cars screens change.
class CarActions {
  CarActions(this._ref);

  final Ref _ref;

  CarsRepository get _repository => _ref.read(carsRepositoryProvider);

  /// Saves a new car (returned with its id) or an edited one; its cost
  /// comes with its conversion at the purchase date's ECB rate.
  Future<Car> saveCar(Car car) => _repository.saveCar(car);

  /// Deletes the car with its kilometers, tyres and fittings.
  Future<void> deleteCar(Car car) => _repository.deleteCar(car.id!);

  /// Saves a new month of km (returned with its id) or an edited one.
  Future<CarKm> saveKm(CarKm entry) => _repository.saveKm(entry);

  Future<void> deleteKm(CarKm entry) => _repository.deleteKm(entry.id!);

  /// Adds a new set of tyres (returned with its id), with its first
  /// fitting when [fitting] makes one for its id.
  Future<TyreSet> addTyre(
    TyreSet tyre, {
    TyreFitting Function(int tyreId)? fitting,
  }) => _repository.addTyre(tyre, fitting: fitting);

  /// Saves an edited set of tyres.
  Future<void> saveTyre(TyreSet tyre) => _repository.saveTyre(tyre);

  /// Deletes the set of tyres with its fittings.
  Future<void> deleteTyre(TyreSet tyre) => _repository.deleteTyre(tyre.id!);

  /// Saves a new fitting (returned with its id) or an edited one.
  Future<TyreFitting> saveFitting(TyreFitting fitting) =>
      _repository.saveFitting(fitting);

  Future<void> deleteFitting(TyreFitting fitting) =>
      _repository.deleteFitting(fitting.id!);

  /// Replaces [scope]'s charts (their order included).
  Future<void> saveCharts(CarsScope scope, List<CarsChart> charts) =>
      _repository.saveCharts(scope, charts);

  /// Shows the totals in [currency] from now on.
  Future<void> setCurrency(FinanceCurrency currency) =>
      _repository.saveSettings(CarsSettings(currency: currency));

  /// Deletes everything Cars keeps on this device (when it's removed from
  /// home).
  Future<void> deleteEverything() => _repository.deleteAll();
}
