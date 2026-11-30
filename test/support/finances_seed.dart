import 'package:just_utilities/src/models/finances/balance.dart';
import 'package:just_utilities/src/models/finances/finance_chart.dart';
import 'package:just_utilities/src/models/finances/finances_settings.dart';
import 'package:just_utilities/src/models/finances/salary.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/year_month.dart';
import 'package:just_utilities/src/repositories/finances/finances_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/utils/ids.dart';

/// A month-end balance (made-up figures; the user's own stay out of the
/// repository).
Balance balance(
  String month,
  double amount, {
  FinanceCurrency currency = FinanceCurrency.sek,
  double otherSavings = 0,
  bool oneOff = false,
  String note = '',
}) => Balance(
  uuid: newUuid(),
  month: YearMonth.parse(month),
  amount: amount,
  currency: currency,
  otherSavings: otherSavings,
  oneOff: oneOff,
  note: note,
);

Salary salary(
  String month,
  double net,
  double gross, {
  FinanceCurrency currency = FinanceCurrency.sek,
}) => Salary(
  uuid: newUuid(),
  month: YearMonth.parse(month),
  net: net,
  gross: gross,
  currency: currency,
);

/// Nov 2025 – May 2026 in SEK: February is a one-off (−85 000, "Bought a
/// car") and April has no balance.
List<Balance> sampleBalances() => [
  balance('2025-11', 100000),
  balance('2025-12', 110000),
  balance('2026-01', 125000),
  balance('2026-02', 40000, oneOff: true, note: 'Bought a car'),
  balance('2026-03', 52000),
  balance('2026-05', 70000),
];

/// Nov 2025 – May 2026 in SEK, without April.
List<Salary> sampleSalaries() => [
  salary('2025-11', 30000, 40000),
  salary('2025-12', 30000, 40000),
  salary('2026-01', 31000, 42000),
  salary('2026-02', 31000, 42000),
  salary('2026-03', 31000, 42000),
  salary('2026-05', 32000, 44000),
];

/// Stores [sampleBalances] and [sampleSalaries] (or the given ones), the
/// given charts on each tab, and the currency of the totals when given.
Future<void> Function(AppDatabase db) seedFinances({
  List<Balance>? balances,
  List<Salary>? salaries,
  Map<FinancesTab, List<FinanceChartKind>> charts = const {},
  FinanceCurrency? currency = FinanceCurrency.sek,
}) => (db) async {
  final repository = FinancesRepository(db);
  for (final item in balances ?? sampleBalances()) {
    await repository.saveBalance(item);
  }
  for (final item in salaries ?? sampleSalaries()) {
    await repository.saveSalary(item);
  }
  for (final MapEntry(key: tab, value: kinds) in charts.entries) {
    await repository.saveCharts(tab, [
      for (final kind in kinds) newFinanceChart(kind),
    ]);
  }
  if (currency != null) {
    await repository.saveSettings(FinancesSettings(currency: currency));
  }
};
