import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/balance.dart';
import '../models/finance_chart.dart';
import '../models/finance_currency.dart';
import '../models/finances_settings.dart';
import '../models/salary.dart';
import '../repositories/finances_repository.dart';
import 'finances_providers.dart';

final financeActionsProvider = Provider<FinanceActions>(FinanceActions.new);

/// What the Finances screens change.
class FinanceActions {
  FinanceActions(this._ref);

  final Ref _ref;

  FinancesRepository get _repository => _ref.read(financesRepositoryProvider);

  /// Saves a new or edited balance (the form checks that its month has no
  /// other).
  Future<Balance> saveBalance(Balance balance) =>
      _repository.saveBalance(balance);

  Future<void> deleteBalance(Balance balance) =>
      _repository.deleteBalance(balance.id!);

  /// Saves a new or edited salary (the form checks that its month has no
  /// other).
  Future<Salary> saveSalary(Salary salary) => _repository.saveSalary(salary);

  Future<void> deleteSalary(Salary salary) =>
      _repository.deleteSalary(salary.id!);

  /// Replaces [tab]'s charts (their order included).
  Future<void> saveCharts(FinancesTab tab, List<FinanceChart> charts) =>
      _repository.saveCharts(tab, charts);

  /// Shows the totals in [currency] from now on.
  Future<void> setCurrency(FinanceCurrency currency) =>
      _repository.saveSettings(FinancesSettings(currency: currency));

  /// Deletes everything Finances keeps on this device (when it's removed
  /// from home); the exchange rates are shared, so they stay.
  Future<void> deleteEverything() => _repository.deleteAll();
}
