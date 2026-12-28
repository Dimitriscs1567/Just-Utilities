import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/finances/balance.dart';
import 'package:just_utilities/src/models/finances/finances_math.dart';
import 'package:just_utilities/src/models/finances/salary.dart';
import 'package:just_utilities/src/models/shared/chart_period.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/fx_rates.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/shared/year_month.dart';

import '../support/finances_seed.dart';

const inSek = FinanceConverter(FinanceCurrency.sek, null);

final rates = FxRates(
  date: const LocalDate(2026, 11, 27),
  perEuro: const {'SEK': 11, 'USD': 1.05},
  fetchedAt: DateTime.utc(2026, 11, 27, 16),
);

YearMonth month(String value) => YearMonth.parse(value);

void main() {
  group('YearMonth', () {
    test('reads and writes yyyy-MM, and refuses anything else', () {
      expect(month('2026-01'), const YearMonth(2026, 1));
      expect(const YearMonth(2026, 1).toString(), '2026-01');
      for (final bad in ['2026-13', '2026-00', '2026-1', '26-01', '']) {
        expect(() => month(bad), throwsFormatException, reason: bad);
      }
    });

    test('counts months across years', () {
      expect(month('2025-11').addMonths(3), month('2026-02'));
      expect(month('2026-02').addMonths(-2), month('2025-12'));
      expect(month('2025-11').monthsUntil(month('2026-02')), 3);
      expect(month('2026-02').monthsUntil(month('2025-11')), -3);
      expect(month('2025-12').isBefore(month('2026-01')), isTrue);
    });

    test('knows its first and last day', () {
      expect(month('2024-02').lastDay, const LocalDate(2024, 2, 29));
      expect(month('2026-02').lastDay, const LocalDate(2026, 2, 28));
      expect(month('2026-12').lastDay, const LocalDate(2026, 12, 31));
      expect(month('2026-12').firstDay, const LocalDate(2026, 12, 1));
      expect(YearMonth.of(const LocalDate(2026, 11, 28)), month('2026-11'));
    });
  });

  test('money converts through the euro, and needs no rate to itself', () {
    expect(convertMoney(1100, 'SEK', 'SEK', null), 1100);
    expect(convertMoney(1100, 'SEK', 'EUR', rates), closeTo(100, 1e-9));
    expect(convertMoney(100, 'EUR', 'SEK', rates), closeTo(1100, 1e-9));
    expect(convertMoney(105, 'USD', 'SEK', rates), closeTo(1100, 1e-9));
    expect(convertMoney(100, 'EUR', 'SEK', null), isNull);
    expect(convertMoney(100, 'EUR', 'NOK', rates), isNull);
  });

  group('savings', () {
    test('each balance adds what it changed since the one before', () {
      final months = savingsMonths(sampleBalances().reversed.toList(), inSek)!;

      expect(
        [for (final m in months) m.month.toString()],
        ['2025-11', '2025-12', '2026-01', '2026-02', '2026-03', '2026-05'],
      );
      expect(
        [for (final m in months) m.change],
        [null, 10000, 15000, -85000, 12000, 18000],
      );
      // May's change covers April too, which has no balance.
      expect([for (final m in months) m.months], [1, 1, 1, 1, 1, 2]);
      expect(
        [for (final m in months) m.counts],
        [false, true, true, false, true, true],
      );
    });

    test('a balance in another currency is converted, or waits for a rate', () {
      final balances = [
        balance('2026-01', 10000),
        balance('2026-02', 1000, currency: FinanceCurrency.eur),
      ];
      expect(savingsMonths(balances, inSek), isNull);

      final months = savingsMonths(
        balances,
        FinanceConverter(FinanceCurrency.sek, rates),
      )!;
      expect(months.last.amount, closeTo(11000, 1e-9));
      expect(months.last.change, closeTo(1000, 1e-9));
    });

    test('one-offs are left out, and gaps count every month', () {
      final months = savingsMonths(sampleBalances(), inSek)!;
      final pay = netPayByMonth(salaryMonths(sampleSalaries(), inSek)!);
      final total = SavingsTotal.of(months, pay);

      // Dec +10 000, Jan +15 000, Mar +12 000, Apr–May +18 000; Feb's
      // −85 000 is a one-off.
      expect(total.saved, 55000);
      expect(total.months, 5);
      expect(total.perMonth, 11000);
      // Each month's savings are made from the month before's salary. May's
      // change covers April too, so it needs April's, which is missing: the
      // share is over Dec, Jan and Mar, 37 000 of the 91 000 paid in Nov,
      // Dec and Feb.
      expect(total.savedWithPay, 37000);
      expect(total.netPay, 91000);
      expect(total.shareOfNetPay, closeTo(37000 / 91000, 1e-12));
    });

    test("a salary, paid at the end of its month, counts in the next month's "
        'savings', () {
      final months = savingsMonths([
        balance('2026-06', 100000),
        balance('2026-07', 110000),
        balance('2026-08', 120000),
        balance('2026-09', 60000, oneOff: true),
        balance('2026-11', 90000),
      ], inSek)!;
      // November's change covers October too.
      expect(
        [for (final m in months.skip(1)) m.payMonths.join(', ')],
        ['2026-06', '2026-07', '2026-08', '2026-09, 2026-10'],
      );

      final pay = netPayByMonth(
        salaryMonths([
          salary('2026-06', 40000, 60000),
          salary('2026-07', 20000, 30000),
          salary('2026-08', 30000, 45000),
          salary('2026-09', 50000, 75000),
          salary('2026-10', 10000, 15000),
        ], inSek)!,
      );
      // July's 10 000 are a quarter of June's salary, not half of July's;
      // November's own salary isn't needed.
      expect(shareOfNetPayByMonth(months, pay), [
        (month('2026-07'), 10000 / 40000),
        (month('2026-08'), 10000 / 20000),
        (month('2026-11'), 30000 / 60000),
      ]);
      // August's salary is left out with September, the one-off.
      final total = SavingsTotal.of(months, pay);
      expect(total.savedWithPay, 50000);
      expect(total.netPay, 120000);

      // July's own salary doesn't stand in for June's.
      pay.remove(month('2026-06'));
      expect(
        [for (final (m, _) in shareOfNetPayByMonth(months, pay)) '$m'],
        ['2026-08', '2026-11'],
      );
    });

    test('years are newest first, each with its own months', () {
      final months = savingsMonths(sampleBalances(), inSek)!;
      final pay = netPayByMonth(salaryMonths(sampleSalaries(), inSek)!);
      final years = savingsYears(months, pay);

      expect([for (final y in years) y.year], [2026, 2025]);
      // January's change (Jan − Dec) is 2026's, and so December's salary,
      // which it's made from, counts in 2026's share: 27 000 of the 61 000
      // paid in Dec and Feb.
      expect(years[0].total.saved, 45000);
      expect(years[0].total.months, 4);
      expect(years[0].total.perMonth, 11250);
      expect(years[0].total.shareOfNetPay, closeTo(27000 / 61000, 1e-12));
      // 2025 starts with the first balance, which has no change.
      expect(years[1].total.saved, 10000);
      expect(years[1].total.months, 1);
      expect(years[1].total.shareOfNetPay, closeTo(10000 / 30000, 1e-12));
    });

    test('a year with nothing that counts is left out', () {
      final months = savingsMonths([
        balance('2025-12', 1000),
        balance('2026-01', 500, oneOff: true),
      ], inSek)!;
      expect(savingsYears(months, const {}), isEmpty);
    });

    test("the card's figures", () {
      final months = savingsMonths(sampleBalances(), inSek)!;
      final pay = netPayByMonth(salaryMonths(sampleSalaries(), inSek)!);
      final summary = SavingsSummary.of(months, pay)!;

      expect(summary.latest.month, month('2026-05'));
      expect(summary.latest.amount, 70000);
      expect(summary.latest.change, 18000);
      expect(summary.year.year, 2026);
      expect(summary.year.total.saved, 45000);
      expect(summary.sinceStart.perMonth, 11000);
      expect(summary.first, month('2025-11'));
      expect(summary.hasOneOffs, isTrue);
      expect(SavingsSummary.of(const [], pay), isNull);
    });

    test("each month's share of the month before's net pay", () {
      final months = savingsMonths(sampleBalances(), inSek)!;
      final pay = netPayByMonth(salaryMonths(sampleSalaries(), inSek)!);

      expect(shareOfNetPayByMonth(months, pay), [
        (month('2025-12'), 10000 / 30000),
        (month('2026-01'), 15000 / 30000),
        (month('2026-03'), 12000 / 31000),
      ]);
    });

    group('other savings', () {
      // Nov's are the first balance's; Jan is a one-off; Mar's change
      // covers February too, so it's made from Jan's and Feb's salaries.
      final balances = [
        balance('2025-11', 100000, otherSavings: 2000),
        balance('2025-12', 104000, otherSavings: 3000),
        balance('2026-01', 90000, otherSavings: 3000, oneOff: true),
        balance('2026-03', 95000, otherSavings: 4000),
      ];
      final pay = netPayByMonth(
        salaryMonths([
          for (final m in ['2025-11', '2025-12', '2026-01', '2026-02'])
            salary(m, 30000, 40000),
        ], inSek)!,
      );

      test('count in what a month saved, not in its balance', () {
        final months = savingsMonths(balances, inSek)!;

        expect(
          [for (final m in months) m.amount],
          [100000, 104000, 90000, 95000],
        );
        expect([for (final m in months) m.change], [null, 4000, -14000, 5000]);
        // The first balance has no change, so its other savings don't
        // count either.
        expect([for (final m in months) m.saved], [null, 7000, -11000, 9000]);
        expect([for (final m in months) m.counts], [false, true, false, true]);
      });

      test('add up without the first balance and the one-off', () {
        final months = savingsMonths(balances, inSek)!;
        final total = SavingsTotal.of(months, pay);

        // Dec +7 000, Feb–Mar +9 000.
        expect(total.saved, 16000);
        expect(total.months, 3);
        expect(total.perMonth, closeTo(16000 / 3, 1e-9));
        expect(total.savedWithPay, 16000);
        expect(total.netPay, 90000);
        expect(total.shareOfNetPay, closeTo(16000 / 90000, 1e-12));

        final years = savingsYears(months, pay);
        expect([for (final y in years) y.year], [2026, 2025]);
        expect(years[0].total.saved, 9000);
        expect(years[0].total.months, 2);
        expect(years[1].total.saved, 7000);

        expect(shareOfNetPayByMonth(months, pay), [
          (month('2025-12'), 7000 / 30000),
          (month('2026-03'), 9000 / 60000),
        ]);

        final summary = SavingsSummary.of(months, pay)!;
        expect(summary.latest.saved, 9000);
        expect(summary.latest.otherSavings, 4000);
      });

      test('are converted with their balance', () {
        final months = savingsMonths([
          balance('2026-01', 10000),
          balance(
            '2026-02',
            1000,
            currency: FinanceCurrency.eur,
            otherSavings: 100,
          ),
        ], FinanceConverter(FinanceCurrency.sek, rates))!;

        expect(months.last.amount, closeTo(11000, 1e-9));
        expect(months.last.otherSavings, closeTo(1100, 1e-9));
        expect(months.last.change, closeTo(1000, 1e-9));
        expect(months.last.saved, closeTo(2100, 1e-9));
      });
    });
  });

  group('salary', () {
    test('tax is gross − net, as a fraction of gross', () {
      final salary = sampleSalaries().first;
      expect(salary.tax, 10000);
      expect(salary.taxFraction, 0.25);
    });

    test('a salary in another currency is converted', () {
      final salaries = [
        Salary(
          uuid: 'eur',
          month: month('2026-01'),
          net: 3000,
          gross: 4000,
          currency: FinanceCurrency.eur,
        ),
      ];
      expect(salaryMonths(salaries, inSek), isNull);
      final converted = salaryMonths(
        salaries,
        FinanceConverter(FinanceCurrency.sek, rates),
      )!.single;
      expect(converted.net, closeTo(33000, 1e-9));
      expect(converted.gross, closeTo(44000, 1e-9));
      expect(converted.taxFraction, closeTo(0.25, 1e-12));
    });

    test("a total's tax % weighs each month by its gross", () {
      final total = SalaryTotal.of(
        salaryMonths([
          salary('2026-01', 10000, 20000), // 50%
          salary('2026-02', 80000, 100000), // 20%
        ], inSek)!,
      );
      expect(total.tax, 30000);
      // Not (50% + 20%) ÷ 2.
      expect(total.taxFraction, 0.25);
      expect(total.netPerMonth, 45000);
    });

    test('years are newest first; the card has the latest month', () {
      final months = salaryMonths(sampleSalaries(), inSek)!;
      final years = salaryYears(months);
      expect([for (final y in years) y.year], [2026, 2025]);
      expect(years[0].total.net, 125000);
      expect(years[0].total.gross, 170000);
      expect(years[0].total.taxFraction, closeTo(45000 / 170000, 1e-12));
      expect(years[1].total.taxFraction, 0.25);

      final summary = SalarySummary.of(months)!;
      expect(summary.latest.month, month('2026-05'));
      expect(summary.year.total.months, 4);
      expect(summary.sinceStart.net, 185000);
      expect(summary.first, month('2025-11'));
      expect(SalarySummary.of(const []), isNull);
    });
  });

  test('a month is in a period when any of its days is', () {
    const today = LocalDate(2026, 11, 29);
    final pastMonth = ChartPeriod.month1.start(today);
    expect(monthInPeriod(month('2026-10'), pastMonth), isTrue);
    expect(monthInPeriod(month('2026-09'), pastMonth), isFalse);
    final thisYear = ChartPeriod.ytd.start(today);
    expect(monthInPeriod(month('2026-01'), thisYear), isTrue);
    expect(monthInPeriod(month('2025-12'), thisYear), isFalse);
    expect(
      monthInPeriod(month('2019-10'), ChartPeriod.all.start(today)),
      isTrue,
    );
  });

  test('balances and salaries read back what they save', () {
    final one = balance(
      '2026-02',
      40000,
      otherSavings: 2500,
      oneOff: true,
      note: 'Bought a car',
    );
    expect(Balance.fromJson(7, one.toJson()), one.copyWith(id: 7));
    expect(one.copyWith(id: 7).otherSavings, 2500);
    final pay = sampleSalaries().last;
    expect(Salary.fromJson(3, pay.toJson()), pay.copyWith(id: 3));
  });
}
