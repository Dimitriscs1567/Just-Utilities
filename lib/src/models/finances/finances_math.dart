import '../shared/finance_currency.dart';
import '../shared/fx_rates.dart';
import '../shared/local_date.dart';
import '../shared/year_month.dart';
import 'balance.dart';
import 'salary.dart';

/// Converts Finances' amounts into the currency its totals are in ([to]),
/// at today's ECB rates.
class FinanceConverter {
  const FinanceConverter(this.to, this.rates);

  final FinanceCurrency to;
  final FxRates? rates;

  /// [amount] in [from], in [to]; null when there's no rate for it yet.
  double? call(double amount, FinanceCurrency from) =>
      convertMoney(amount, from.code, to.code, rates);
}

/// A month's balance in the totals' currency, and what the month saved:
/// the balance's change since the one before it, plus the money saved
/// elsewhere (which isn't in the balance).
class SavingsMonth {
  const SavingsMonth({
    required this.balance,
    required this.amount,
    required this.otherSavings,
    required this.change,
    required this.months,
  });

  final Balance balance;

  /// The balance in the totals' currency.
  final double amount;

  /// The balance's other savings in the totals' currency.
  final double otherSavings;

  /// [amount] minus the balance before it; null for the first balance.
  final double? change;

  /// The months [change] covers: 1, or more after months without a
  /// balance.
  final int months;

  YearMonth get month => balance.month;

  bool get oneOff => balance.oneOff;

  /// What the months saved: [change] plus [otherSavings]. Null for the
  /// first balance: with nothing before it there's no change, so its other
  /// savings don't count either.
  double? get saved => switch (change) {
    final change? => change + otherSavings,
    null => null,
  };

  /// Whether [saved] counts as savings: there is one, and the month isn't a
  /// one-off (whose other savings are left out with it).
  bool get counts => change != null && !oneOff;

  /// The months whose salaries the savings were made from. A salary is paid
  /// at the end of its month, so it counts in the next month's savings:
  /// July's are made from June's salary. That's the month before each one
  /// [change] covers.
  Iterable<YearMonth> get payMonths sync* {
    for (var back = months; back >= 1; back--) {
      yield month.addMonths(-back);
    }
  }
}

/// Every balance as a [SavingsMonth], in month order; null when one of them
/// can't be converted yet.
List<SavingsMonth>? savingsMonths(
  List<Balance> balances,
  FinanceConverter convert,
) {
  final sorted = [...balances]..sort((a, b) => a.month.compareTo(b.month));
  final months = <SavingsMonth>[];
  SavingsMonth? previous;
  for (final balance in sorted) {
    final amount = convert(balance.amount, balance.currency);
    final otherSavings = convert(balance.otherSavings, balance.currency);
    if (amount == null || otherSavings == null) return null;
    final month = SavingsMonth(
      balance: balance,
      amount: amount,
      otherSavings: otherSavings,
      change: previous == null ? null : amount - previous.amount,
      months: previous == null ? 1 : previous.month.monthsUntil(balance.month),
    );
    months.add(month);
    previous = month;
  }
  return months;
}

/// A month's salary in the totals' currency.
class SalaryMonth {
  const SalaryMonth({
    required this.salary,
    required this.net,
    required this.gross,
  });

  final Salary salary;
  final double net;
  final double gross;

  YearMonth get month => salary.month;

  double get tax => gross - net;

  /// The tax as a fraction of gross.
  double get taxFraction => gross == 0 ? 0 : tax / gross;
}

/// Every salary as a [SalaryMonth], in month order; null when one of them
/// can't be converted yet.
List<SalaryMonth>? salaryMonths(
  List<Salary> salaries,
  FinanceConverter convert,
) {
  final sorted = [...salaries]..sort((a, b) => a.month.compareTo(b.month));
  final months = <SalaryMonth>[];
  for (final salary in sorted) {
    final net = convert(salary.net, salary.currency);
    final gross = convert(salary.gross, salary.currency);
    if (net == null || gross == null) return null;
    months.add(SalaryMonth(salary: salary, net: net, gross: gross));
  }
  return months;
}

/// Each month's net pay, for the share of net pay saved.
Map<YearMonth, double> netPayByMonth(List<SalaryMonth> salaries) => {
  for (final salary in salaries) salary.month: salary.net,
};

/// What was saved over some months, one-offs left out.
class SavingsTotal {
  const SavingsTotal({
    required this.saved,
    required this.months,
    required this.savedWithPay,
    required this.netPay,
  });

  /// What the [months] that count saved (each its balance's change plus its
  /// other savings), with [netPay] (each month's net pay) for the share
  /// saved: a month's savings count there with the net pay they were made
  /// from (the month before's: see [SavingsMonth.payMonths]), when all of
  /// it is known.
  factory SavingsTotal.of(
    Iterable<SavingsMonth> months,
    Map<YearMonth, double> netPay,
  ) {
    var saved = 0.0;
    var count = 0;
    var savedWithPay = 0.0;
    var pay = 0.0;
    for (final month in months) {
      if (!month.counts) continue;
      final monthSaved = month.saved!;
      saved += monthSaved;
      count += month.months;
      final nets = [for (final paid in month.payMonths) netPay[paid]];
      if (nets.contains(null)) continue;
      savedWithPay += monthSaved;
      for (final net in nets) {
        pay += net!;
      }
    }
    return SavingsTotal(
      saved: saved,
      months: count,
      savedWithPay: savedWithPay,
      netPay: pay,
    );
  }

  /// The months' savings added up.
  final double saved;

  /// How many months they cover.
  final int months;

  /// The part of [saved] whose salaries are known, and the net pay it was
  /// made from.
  final double savedWithPay;
  final double netPay;

  bool get isEmpty => months == 0;

  /// A month on average; null when no month counts.
  double? get perMonth => months == 0 ? null : saved / months;

  /// The share of net pay saved: [savedWithPay] ÷ [netPay]; null without
  /// net pay.
  double? get shareOfNetPay => netPay <= 0 ? null : savedWithPay / netPay;
}

/// A calendar year's savings.
class SavingsYear {
  const SavingsYear({required this.year, required this.total});

  final int year;
  final SavingsTotal total;
}

/// Every year with months that count, newest first. A month's savings
/// belong to the year of its month (January's change is January's balance
/// − December's, made from December's salary).
List<SavingsYear> savingsYears(
  List<SavingsMonth> months,
  Map<YearMonth, double> netPay,
) {
  final byYear = <int, List<SavingsMonth>>{};
  for (final month in months) {
    byYear.putIfAbsent(month.month.year, () => []).add(month);
  }
  final years = [...byYear.keys]..sort((a, b) => b - a);
  return [
    for (final year in years)
      if (SavingsTotal.of(byYear[year]!, netPay) case final total
          when !total.isEmpty)
        SavingsYear(year: year, total: total),
  ];
}

/// What the Savings tab's card shows.
class SavingsSummary {
  const SavingsSummary({
    required this.latest,
    required this.year,
    required this.sinceStart,
    required this.first,
    required this.hasOneOffs,
  });

  /// Null without balances.
  static SavingsSummary? of(
    List<SavingsMonth> months,
    Map<YearMonth, double> netPay,
  ) {
    if (months.isEmpty) return null;
    final latest = months.last;
    final year = latest.month.year;
    return SavingsSummary(
      latest: latest,
      year: SavingsYear(
        year: year,
        total: SavingsTotal.of(
          months.where((month) => month.month.year == year),
          netPay,
        ),
      ),
      sinceStart: SavingsTotal.of(months, netPay),
      first: months.first.month,
      hasOneOffs: months.any((month) => month.oneOff),
    );
  }

  /// The latest balance.
  final SavingsMonth latest;

  /// The latest balance's year, so far.
  final SavingsYear year;

  /// Every month that counts.
  final SavingsTotal sinceStart;

  /// The first balance's month.
  final YearMonth first;

  /// Whether some month is a one-off (left out of [sinceStart]).
  final bool hasOneOffs;
}

/// Salaries added up over some months.
class SalaryTotal {
  const SalaryTotal({
    required this.months,
    required this.net,
    required this.gross,
  });

  factory SalaryTotal.of(Iterable<SalaryMonth> months) {
    var count = 0;
    var net = 0.0;
    var gross = 0.0;
    for (final month in months) {
      count++;
      net += month.net;
      gross += month.gross;
    }
    return SalaryTotal(months: count, net: net, gross: gross);
  }

  final int months;
  final double net;
  final double gross;

  double get tax => gross - net;

  bool get isEmpty => months == 0;

  /// The tax as a fraction of gross over the months (each month weighs by
  /// its gross); null without any.
  double? get taxFraction => gross <= 0 ? null : tax / gross;

  /// Net pay a month on average; null without months.
  double? get netPerMonth => months == 0 ? null : net / months;
}

/// A calendar year's salaries.
class SalaryYear {
  const SalaryYear({required this.year, required this.total});

  final int year;
  final SalaryTotal total;
}

/// Every year with a salary, newest first.
List<SalaryYear> salaryYears(List<SalaryMonth> months) {
  final byYear = <int, List<SalaryMonth>>{};
  for (final month in months) {
    byYear.putIfAbsent(month.month.year, () => []).add(month);
  }
  final years = [...byYear.keys]..sort((a, b) => b - a);
  return [
    for (final year in years)
      SalaryYear(year: year, total: SalaryTotal.of(byYear[year]!)),
  ];
}

/// What the Salary tab's card shows.
class SalarySummary {
  const SalarySummary({
    required this.latest,
    required this.year,
    required this.sinceStart,
    required this.first,
  });

  /// Null without salaries.
  static SalarySummary? of(List<SalaryMonth> months) {
    if (months.isEmpty) return null;
    final latest = months.last;
    final year = latest.month.year;
    return SalarySummary(
      latest: latest,
      year: SalaryYear(
        year: year,
        total: SalaryTotal.of(
          months.where((month) => month.month.year == year),
        ),
      ),
      sinceStart: SalaryTotal.of(months),
      first: months.first.month,
    );
  }

  /// The latest salary.
  final SalaryMonth latest;

  /// The latest salary's year, so far.
  final SalaryYear year;
  final SalaryTotal sinceStart;

  /// The first salary's month.
  final YearMonth first;
}

/// Finances' balances and salaries as typed, and in the totals' currency.
class FinancesFigures {
  const FinancesFigures({
    required this.currency,
    required this.balances,
    required this.salaries,
    required this.savings,
    required this.pay,
  });

  factory FinancesFigures.of({
    required List<Balance> balances,
    required List<Salary> salaries,
    required FinanceConverter convert,
  }) => FinancesFigures(
    currency: convert.to,
    balances: balances,
    salaries: salaries,
    savings: savingsMonths(balances, convert),
    pay: salaryMonths(salaries, convert),
  );

  /// The totals' currency.
  final FinanceCurrency currency;

  /// As typed, by month.
  final List<Balance> balances;
  final List<Salary> salaries;

  /// Every balance in [currency]; null while one can't be converted (no
  /// rate yet).
  final List<SavingsMonth>? savings;

  /// Every salary in [currency]; null while one can't be converted.
  final List<SalaryMonth>? pay;

  /// Each month's net pay in [currency]; empty while [pay] is null.
  Map<YearMonth, double> get netPay => netPayByMonth(pay ?? const []);
}

/// Whether [month] is in a chart period that starts on [start] (null:
/// everything): it is when any of its days is.
bool monthInPeriod(YearMonth month, LocalDate? start) =>
    start == null || !month.lastDay.isBefore(start);

/// Each counted month's savings as a fraction of the net pay they were made
/// from (the month before's), for months whose every
/// [SavingsMonth.payMonths] has a salary.
List<(YearMonth, double)> shareOfNetPayByMonth(
  Iterable<SavingsMonth> months,
  Map<YearMonth, double> netPay,
) => [
  for (final month in months)
    if (SavingsTotal.of([month], netPay).shareOfNetPay case final share?)
      (month.month, share),
];
