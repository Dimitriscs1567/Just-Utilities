import 'dart:math' as math;

import '../shared/dated_amounts.dart';
import '../shared/fill_in_order.dart';
import '../shared/finance_currency.dart';
import '../shared/fx_rates.dart';
import '../shared/local_date.dart';
import '../shared/year_month.dart';
import 'rent.dart';
import 'rent_change.dart';
import 'rent_payment.dart';

/// Less than this is nothing: rents and payments are in cents.
const _cent = 0.005;

/// A rent with everything it has: its changes and its payments. Its months
/// aren't stored: they're worked out from it, so every month that has come
/// since the app was last open is there at once.
class RentWork {
  RentWork({
    required this.rent,
    required Iterable<RentChange> changes,
    required Iterable<RentPayment> payments,
  }) : changes = [...changes]..sort(_byMonth),
       payments = [...payments]..sort(_byDate);

  final Rent rent;

  /// By month.
  final List<RentChange> changes;

  /// By date.
  final List<RentPayment> payments;

  /// The rent of [month]: that of the latest change on or before it, else
  /// the rent's own. The first month's rent is always the rent's own, so a
  /// change on or before it doesn't count.
  double rentOf(YearMonth month) {
    var amount = rent.amount;
    for (final change in changes) {
      if (change.month.isAfter(month)) break;
      if (change.month.isAfter(rent.firstMonth)) amount = change.amount;
    }
    return amount;
  }

  /// The months due by the end of [date], oldest first: each month is due
  /// from its 1st, from the first month to [date]'s month, or to the last
  /// month when that's earlier. Empty before the first month.
  List<YearMonth> monthsBy(LocalDate date) {
    final now = YearMonth.of(date);
    final last = rent.lastMonth;
    final end = last != null && last.isBefore(now) ? last : now;
    return [
      for (
        var month = rent.firstMonth;
        !month.isAfter(end);
        month = month.addMonths(1)
      )
        month,
    ];
  }

  /// What's due and paid by the end of [date].
  RentStatus statusOn(LocalDate date) {
    final months = monthsBy(date);
    final rents = [for (final month in months) rentOf(month)];
    var paid = 0.0;
    for (final payment in payments) {
      if (!payment.date.isAfter(date)) paid += payment.inRent;
    }
    final parts = fillInOrder(rents, paid);
    return RentStatus(
      work: this,
      months: [
        for (final (index, month) in months.indexed)
          MonthStatus(month: month, rent: rents[index], paid: parts[index]),
      ],
      paid: paid,
    );
  }

  /// The currency a new payment starts in: its latest payment's (the last
  /// added), else the rent's.
  FinanceCurrency get lastCurrency {
    RentPayment? latest;
    for (final payment in payments) {
      if (latest == null || (payment.id ?? 0) > (latest.id ?? 0)) {
        latest = payment;
      }
    }
    return latest?.currency ?? rent.currency;
  }
}

int _byMonth(RentChange a, RentChange b) {
  final byMonth = a.month.compareTo(b.month);
  return byMonth != 0 ? byMonth : (a.id ?? 0).compareTo(b.id ?? 0);
}

int _byDate(RentPayment a, RentPayment b) {
  final byDate = a.date.compareTo(b.date);
  return byDate != 0 ? byDate : (a.id ?? 0).compareTo(b.id ?? 0);
}

/// [rents] with their changes and payments, in the rents' order.
List<RentWork> rentsWork({
  required List<Rent> rents,
  required List<RentChange> changes,
  required List<RentPayment> payments,
}) => [
  for (final rent in rents)
    RentWork(
      rent: rent,
      changes: [
        for (final change in changes)
          if (change.rentId == rent.id) change,
      ],
      payments: [
        for (final payment in payments)
          if (payment.rentId == rent.id) payment,
      ],
    ),
];

/// One month of a rent: its rent and its part of the payments.
class MonthStatus {
  const MonthStatus({
    required this.month,
    required this.rent,
    required this.paid,
  });

  final YearMonth month;
  final double rent;

  /// Its part of the rent's payments.
  final double paid;

  /// What's still to pay for it.
  double get left => rent - paid >= _cent ? rent - paid : 0;

  bool get paidInFull => left == 0;
}

/// A rent's months due (oldest first, each with its part of the payments),
/// its payments and what's unpaid, at one moment, in its currency.
class RentStatus {
  const RentStatus({
    required this.work,
    required this.months,
    required this.paid,
  });

  final RentWork work;

  /// Oldest first: the order payments fill them.
  final List<MonthStatus> months;

  /// Its payments added up, in its currency.
  final double paid;

  Rent get rent => work.rent;

  /// By month.
  List<RentChange> get changes => work.changes;

  /// By date.
  List<RentPayment> get payments => work.payments;

  /// Its months' rents added up.
  double get due => months.fold(0, (sum, month) => sum + month.rent);

  /// What's still to pay.
  double get unpaid => due - paid >= _cent ? due - paid : 0;

  /// What's been paid beyond every month due so far; it pays the next
  /// months as they come.
  double get ahead => paid - due >= _cent ? paid - due : 0;

  /// What's paid of what's due: [paid], without what's paid ahead.
  double get paidOfDue => math.min(paid, due);

  /// The share of what's due that's paid, 0 to 1.
  double get paidFraction =>
      due <= 0 ? (paid > 0 ? 1 : 0) : (paid / due).clamp(0, 1);

  /// Whether its first month has come.
  bool get started => months.isNotEmpty;

  /// Whether its last month has come: no months come after it, so money
  /// paid ahead is overpaid.
  bool get ended =>
      rent.lastMonth != null &&
      months.isNotEmpty &&
      months.last.month == rent.lastMonth;

  /// The months not paid in full, newest first.
  List<MonthStatus> get unpaidMonths => [
    for (final month in months.reversed)
      if (!month.paidInFull) month,
  ];

  /// The first and the last month paid in full: they come first, as
  /// payments fill the oldest months first. Null when none is.
  (YearMonth, YearMonth)? get paidInFull {
    var count = 0;
    while (count < months.length && months[count].paidInFull) {
      count++;
    }
    return count == 0 ? null : (months.first.month, months[count - 1].month);
  }

  /// The rent a month now: the latest month's, or the first month's while
  /// it hasn't started.
  double get monthRent =>
      months.isEmpty ? work.rentOf(rent.firstMonth) : months.last.rent;

  /// What a payment of [amount] (in the rent's currency) would pay, oldest
  /// month first, if [replacing] (the payment being edited, in the rent's
  /// currency) were taken out first.
  RentPaymentEffect effectOf(double amount, {double replacing = 0}) {
    final before = paid - replacing;
    final rents = [for (final month in months) month.rent];
    final was = fillInOrder(rents, before);
    final now = fillInOrder(rents, before + amount);
    final parts = <RentPaymentPart>[];
    for (final (index, month) in months.indexed) {
      final added = now[index] - was[index];
      if (added >= _cent) {
        final left = rents[index] - now[index];
        parts.add(
          RentPaymentPart(
            month: month.month,
            amount: added,
            left: left >= _cent ? left : 0,
          ),
        );
      }
    }
    final due = rents.fold(0.0, (sum, rent) => sum + rent);
    final ahead =
        math.max(0.0, before + amount - due) - math.max(0.0, before - due);
    return RentPaymentEffect(parts: parts, ahead: ahead >= _cent ? ahead : 0);
  }
}

/// What a payment pays: its part of each month it reaches, and what's paid
/// ahead.
class RentPaymentEffect {
  const RentPaymentEffect({required this.parts, required this.ahead});

  /// Oldest month first.
  final List<RentPaymentPart> parts;

  /// What it pays beyond every month due so far.
  final double ahead;
}

/// A payment's part of one month, and what's still to pay for the month
/// after it.
class RentPaymentPart {
  const RentPaymentPart({
    required this.month,
    required this.amount,
    required this.left,
  });

  final YearMonth month;
  final double amount;
  final double left;
}

/// What a chart's scope covers, as dated amounts: one rent, or every rent
/// in the picked currency.
class RentSeries {
  /// [work]'s months due by [today] (each month's rent on its 1st) and its
  /// payments by then, its money × [factor] (into the picked currency).
  factory RentSeries.ofRent(
    RentWork work, {
    required LocalDate today,
    double factor = 1,
  }) => RentSeries(
    rent: [
      for (final month in work.monthsBy(today))
        (month.firstDay, work.rentOf(month) * factor),
    ],
    paid: [
      for (final payment in work.payments)
        if (!payment.date.isAfter(today))
          (payment.date, payment.inRent * factor),
    ],
  );

  /// [parts] together (every rent's, already in one currency).
  factory RentSeries.merge(Iterable<RentSeries> parts) => RentSeries(
    rent: [for (final part in parts) ...part.rent],
    paid: [for (final part in parts) ...part.paid],
  );

  const RentSeries({required this.rent, required this.paid});

  /// Each month's rent, on its 1st.
  final List<DatedAmount> rent;

  /// Payments, on their days.
  final List<DatedAmount> paid;

  bool get isEmpty => rent.isEmpty && paid.isEmpty;

  /// The first day anything happened; null when nothing did.
  LocalDate? get first {
    LocalDate? first;
    for (final (date, _) in [...rent, ...paid]) {
      if (first == null || date.isBefore(first)) first = date;
    }
    return first;
  }
}

/// A calendar year's rent and payments.
class RentYear {
  const RentYear({required this.year, required this.rent, required this.paid});

  final int year;

  /// The rent of its months.
  final double rent;

  /// What was paid in it.
  final double paid;
}

/// Every year with a month due or a payment, newest first.
List<RentYear> rentYears(RentSeries series) {
  final years = <int, List<double>>{};
  for (final (date, amount) in series.rent) {
    years.putIfAbsent(date.year, () => [0, 0])[0] += amount;
  }
  for (final (date, amount) in series.paid) {
    years.putIfAbsent(date.year, () => [0, 0])[1] += amount;
  }
  final sorted = [...years.keys]..sort((a, b) => b - a);
  return [
    for (final year in sorted)
      RentYear(year: year, rent: years[year]![0], paid: years[year]![1]),
  ];
}

/// The overview's totals, in the picked currency.
class RentTotals {
  const RentTotals({
    required this.due,
    required this.paid,
    required this.unpaid,
    required this.ahead,
    required this.monthDue,
  });

  /// Every rent's months so far.
  final double due;

  /// Every payment.
  final double paid;

  /// What's still to pay (one rent's money paid ahead doesn't pay
  /// another's).
  final double unpaid;

  /// What's been paid ahead.
  final double ahead;

  /// The rents of this month.
  final double monthDue;
}

/// Rent's rents with their status today, and everything the overview shows
/// in the picked [currency].
class RentFigures {
  RentFigures({
    required this.currency,
    required this.today,
    required this.work,
    required FxRates? rates,
  }) : statuses = [for (final rent in work) rent.statusOn(today)],
       factors = {
         for (final rent in work)
           rent.rent.id!: convertMoney(
             1,
             rent.rent.currency.code,
             currency.code,
             rates,
           ),
       };

  /// The currency picked on the chip.
  final FinanceCurrency currency;
  final LocalDate today;

  /// Every rent, in the order they were added.
  final List<RentWork> work;

  /// Every rent's status today, in [work]'s order.
  final List<RentStatus> statuses;

  /// What a rent's money is multiplied by to be in [currency]; null while
  /// its rate is missing.
  final Map<int, double?> factors;

  /// Whether some rent can't be converted into [currency] yet.
  bool get missingRates => factors.values.contains(null);

  RentWork? workOf(int rentId) {
    for (final rent in work) {
      if (rent.rent.id == rentId) return rent;
    }
    return null;
  }

  RentStatus? statusOf(int rentId) {
    for (final status in statuses) {
      if (status.rent.id == rentId) return status;
    }
    return null;
  }

  /// The overview's totals; null while a rate is missing.
  late final RentTotals? totals = _totals();

  RentTotals? _totals() {
    if (missingRates) return null;
    var due = 0.0;
    var paid = 0.0;
    var unpaid = 0.0;
    var ahead = 0.0;
    var monthDue = 0.0;
    final month = YearMonth.of(today);
    for (final status in statuses) {
      final factor = factors[status.rent.id]!;
      due += status.due * factor;
      paid += status.paid * factor;
      unpaid += status.unpaid * factor;
      ahead += status.ahead * factor;
      if (status.months.lastOrNull case final last? when last.month == month) {
        monthDue += last.rent * factor;
      }
    }
    return RentTotals(
      due: due,
      paid: paid,
      unpaid: unpaid,
      ahead: ahead,
      monthDue: monthDue,
    );
  }

  /// What the overview's charts draw, in [currency]; null while a rate is
  /// missing.
  late final RentSeries? overviewSeries = missingRates
      ? null
      : RentSeries.merge([
          for (final rent in work)
            RentSeries.ofRent(
              rent,
              today: today,
              factor: factors[rent.rent.id]!,
            ),
        ]);

  /// The rent a payment added on the overview starts on: the rent of the
  /// latest payment added, else the first rent; null without rents.
  Rent? get lastPaid {
    Rent? rent;
    var latest = -1;
    for (final candidate in work) {
      rent ??= candidate.rent;
      for (final payment in candidate.payments) {
        if ((payment.id ?? 0) > latest) {
          latest = payment.id ?? 0;
          rent = candidate.rent;
        }
      }
    }
    return rent;
  }
}
