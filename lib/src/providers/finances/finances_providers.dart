import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/finances/balance.dart';
import '../../models/finances/finance_chart.dart';
import '../../models/finances/finances_math.dart';
import '../../models/finances/finances_settings.dart';
import '../../models/finances/salary.dart';
import '../../models/shared/finance_currency.dart';
import '../../repositories/finances/finances_repository.dart';
import '../shared/database_provider.dart';
import '../shared/exchange_rates_providers.dart';

final financesRepositoryProvider = Provider<FinancesRepository>(
  (ref) => FinancesRepository(ref.watch(databaseProvider)),
);

/// Every balance, by month.
final balancesProvider = StreamProvider<List<Balance>>(
  (ref) => ref.watch(financesRepositoryProvider).watchBalances(),
);

/// Every salary, by month.
final salariesProvider = StreamProvider<List<Salary>>(
  (ref) => ref.watch(financesRepositoryProvider).watchSalaries(),
);

/// A tab's charts, in order.
final financeChartsProvider =
    StreamProvider.family<List<FinanceChart>, FinancesTab>(
      (ref, tab) => ref.watch(financesRepositoryProvider).watchCharts(tab),
    );

/// Every tab's charts.
final allFinanceChartsProvider =
    StreamProvider<Map<FinancesTab, List<FinanceChart>>>(
      (ref) => ref.watch(financesRepositoryProvider).watchAllCharts(),
    );

/// The currency the user picked on the chip; null until they pick one.
final financesSettingsProvider = StreamProvider<FinancesSettings?>(
  (ref) => ref.watch(financesRepositoryProvider).watchSettings(),
);

/// The currency Finances' totals, changes, averages and charts are in: the
/// one picked on the chip, until then the latest balance's (or salary's),
/// else EUR.
final financesCurrencyProvider = Provider<FinanceCurrency>((ref) {
  final picked = ref.watch(financesSettingsProvider).value?.currency;
  if (picked != null) return picked;
  final balances = ref.watch(balancesProvider).value ?? const [];
  final salaries = ref.watch(salariesProvider).value ?? const [];
  return balances.lastOrNull?.currency ??
      salaries.lastOrNull?.currency ??
      FinanceCurrency.eur;
});

/// Whether some amount isn't in the totals' currency, so Finances needs
/// today's ECB rate.
final financesNeedRatesProvider = Provider<bool>((ref) {
  final currency = ref.watch(financesCurrencyProvider);
  final balances = ref.watch(balancesProvider).value ?? const [];
  final salaries = ref.watch(salariesProvider).value ?? const [];
  return balances.any((balance) => balance.currency != currency) ||
      salaries.any((salary) => salary.currency != currency);
});

/// Finances' balances and salaries in the totals' currency; null while
/// they load.
final financesFiguresProvider = Provider<FinancesFigures?>((ref) {
  final balances = ref.watch(balancesProvider).value;
  final salaries = ref.watch(salariesProvider).value;
  final settings = ref.watch(financesSettingsProvider);
  final rates = ref.watch(fxRatesProvider);
  if (balances == null ||
      salaries == null ||
      settings.isLoading ||
      (rates.isLoading && !rates.hasValue)) {
    return null;
  }
  return FinancesFigures.of(
    balances: balances,
    salaries: salaries,
    convert: FinanceConverter(ref.watch(financesCurrencyProvider), rates.value),
  );
});
