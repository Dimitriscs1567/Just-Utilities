import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/rent/rent.dart';
import '../../models/rent/rent_change.dart';
import '../../models/rent/rent_chart.dart';
import '../../models/rent/rent_payment.dart';
import '../../models/rent/rent_settings.dart';
import '../../models/shared/finance_currency.dart';
import '../../repositories/rent/rent_repository.dart';
import 'rent_providers.dart';

final rentActionsProvider = Provider<RentActions>(RentActions.new);

/// What the Rent screens change.
class RentActions {
  RentActions(this._ref);

  final Ref _ref;

  RentRepository get _repository => _ref.read(rentRepositoryProvider);

  /// Saves a new rent (returned with its id) or an edited one.
  Future<Rent> saveRent(Rent rent) => _repository.saveRent(rent);

  /// Deletes the rent with its changes and payments.
  Future<void> deleteRent(Rent rent) => _repository.deleteRent(rent.id!);

  /// Saves a new change (returned with its id) or an edited one.
  Future<RentChange> saveChange(RentChange change) =>
      _repository.saveChange(change);

  Future<void> deleteChange(RentChange change) =>
      _repository.deleteChange(change.id!);

  /// Saves a new payment (returned with its id) or an edited one; one in
  /// its rent's other currency comes with its conversion.
  Future<RentPayment> savePayment(RentPayment payment) =>
      _repository.savePayment(payment);

  Future<void> deletePayment(RentPayment payment) =>
      _repository.deletePayment(payment.id!);

  /// Replaces [scope]'s charts (their order included).
  Future<void> saveCharts(RentScope scope, List<RentChart> charts) =>
      _repository.saveCharts(scope, charts);

  /// Shows every amount in [currency] from now on.
  Future<void> setCurrency(FinanceCurrency currency) =>
      _repository.saveSettings(RentSettings(currency: currency));

  /// Deletes everything Rent keeps on this device (when it's removed from
  /// home); the exchange rates are shared, so they stay.
  Future<void> deleteEverything() => _repository.deleteAll();
}
