import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/rent/rent.dart';
import 'package:just_utilities/src/models/rent/rent_change.dart';
import 'package:just_utilities/src/models/rent/rent_math.dart';
import 'package:just_utilities/src/models/rent/rent_payment.dart';
import 'package:just_utilities/src/models/shared/ecb_conversion.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/fx_rates.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/shared/year_month.dart';

LocalDate d(String date) => LocalDate.parse(date);

YearMonth m(String month) => YearMonth.parse(month);

/// 9,000 kr a month from Aug 2026, 9,500 kr from Oct 2026.
final apartment = Rent(
  id: 1,
  uuid: 'r1',
  name: 'Apartment',
  currency: FinanceCurrency.sek,
  firstMonth: m('2026-08'),
  amount: 9000,
);

final raise = RentChange(
  id: 1,
  uuid: 'c1',
  rentId: 1,
  month: m('2026-10'),
  amount: 9500,
);

RentPayment pay(
  int id,
  String date,
  double amount, {
  int rentId = 1,
  FinanceCurrency currency = FinanceCurrency.sek,
  EcbConversion? conversion,
}) => RentPayment(
  id: id,
  uuid: 'p$id',
  rentId: rentId,
  date: d(date),
  amount: amount,
  currency: currency,
  conversion: conversion,
);

/// 9,000 kr on 28 Jul, 9,000 kr on 30 Aug, and 800 € on 29 Sep saved as
/// 9,000 kr at 11.25.
final payments = [
  pay(1, '2026-07-28', 9000),
  pay(2, '2026-08-30', 9000),
  pay(
    3,
    '2026-09-29',
    800,
    currency: FinanceCurrency.eur,
    conversion: EcbConversion(amount: 9000, rate: 11.25, date: d('2026-09-29')),
  ),
];

RentWork apartmentWork({Rent? rent, List<RentChange>? changes}) => RentWork(
  rent: rent ?? apartment,
  changes: changes ?? [raise],
  payments: payments,
);

/// 400 € a month from Sep 2026 to Feb 2027, paid four times.
final studio = Rent(
  id: 2,
  uuid: 'r2',
  name: 'Studio',
  currency: FinanceCurrency.eur,
  firstMonth: m('2026-09'),
  lastMonth: m('2027-02'),
  amount: 400,
);

final studioWork = RentWork(
  rent: studio,
  changes: const [],
  payments: [
    for (final (index, date) in [
      '2026-09-01',
      '2026-10-01',
      '2026-11-01',
      '2026-11-20',
    ].indexed)
      pay(10 + index, date, 400, rentId: 2, currency: FinanceCurrency.eur),
  ],
);

FxRates rates(double sekPerEuro) => FxRates(
  date: d('2026-11-27'),
  perEuro: {'SEK': sekPerEuro},
  fetchedAt: DateTime.utc(2026, 11, 28),
);

void main() {
  test('each month is due from its 1st, so months that came while the app '
      'was closed are all there', () {
    final work = apartmentWork();
    expect(work.monthsBy(d('2026-07-31')), isEmpty);
    expect(work.monthsBy(d('2026-08-01')), [m('2026-08')]);
    expect(work.monthsBy(d('2026-11-28')), [
      m('2026-08'),
      m('2026-09'),
      m('2026-10'),
      m('2026-11'),
    ]);
    // Two months later, both new months are there at once.
    expect(work.monthsBy(d('2027-01-15')).sublist(4), [
      m('2026-12'),
      m('2027-01'),
    ]);

    // With a last month, none comes after it.
    final ending = apartmentWork(
      rent: Rent(
        id: 1,
        uuid: 'r1',
        name: 'Apartment',
        currency: FinanceCurrency.sek,
        firstMonth: m('2026-08'),
        lastMonth: m('2026-10'),
        amount: 9000,
      ),
    );
    expect(ending.monthsBy(d('2027-01-15')), [
      m('2026-08'),
      m('2026-09'),
      m('2026-10'),
    ]);
  });

  test('a change applies from its month on, until the next one', () {
    final work = apartmentWork(
      changes: [
        raise,
        RentChange(
          id: 2,
          uuid: 'c2',
          rentId: 1,
          month: m('2027-03'),
          amount: 9800,
        ),
      ],
    );
    expect(work.rentOf(m('2026-08')), 9000);
    expect(work.rentOf(m('2026-09')), 9000);
    expect(work.rentOf(m('2026-10')), 9500);
    expect(work.rentOf(m('2027-02')), 9500);
    expect(work.rentOf(m('2027-03')), 9800);

    // The first month's rent is the rent's own.
    final early = apartmentWork(
      changes: [
        RentChange(
          id: 3,
          uuid: 'c3',
          rentId: 1,
          month: m('2026-08'),
          amount: 1,
        ),
      ],
    );
    expect(early.rentOf(m('2026-08')), 9000);
    expect(early.rentOf(m('2026-09')), 9000);
  });

  test('payments add up in the rent\'s currency and pay the oldest months '
      'first', () {
    final status = apartmentWork().statusOn(d('2026-11-28'));
    expect(status.paid, 27000);
    expect(status.due, 37000);
    expect(status.unpaid, 10000);
    expect(status.ahead, 0);
    expect(status.paidOfDue, 27000);
    expect(
      [
        for (final month in status.months)
          (month.month, month.paid, month.left),
      ],
      [
        (m('2026-08'), 9000, 0),
        (m('2026-09'), 9000, 0),
        (m('2026-10'), 9000, 500),
        (m('2026-11'), 0, 9500),
      ],
    );
    expect(status.paidInFull, (m('2026-08'), m('2026-09')));
    expect(
      [for (final month in status.unpaidMonths) month.month],
      [m('2026-11'), m('2026-10')],
    );
    expect(status.monthRent, 9500);
    expect(status.started, isTrue);
    expect(status.ended, isFalse);
  });

  test('money paid before the first month is paid ahead until it comes', () {
    final status = apartmentWork().statusOn(d('2026-07-30'));
    expect(status.started, isFalse);
    expect(status.paid, 9000);
    expect(status.ahead, 9000);
    expect(status.unpaid, 0);
    expect(status.paidInFull, isNull);
    expect(status.monthRent, 9000);

    final next = apartmentWork().statusOn(d('2026-08-01'));
    expect(next.months.single.paidInFull, isTrue);
    expect(next.ahead, 0);
  });

  test('after the last month, more than the rent is overpaid', () {
    final status = studioWork.statusOn(d('2026-11-28'));
    expect(status.due, 1200);
    expect(status.ahead, 400);
    expect(status.paidOfDue, 1200);
    expect(status.ended, isFalse);

    final later = studioWork.statusOn(d('2027-05-01'));
    expect(later.months.last.month, m('2027-02'));
    expect(later.due, 2400);
    expect(later.unpaid, 800);
    expect(later.ended, isTrue);
  });

  test('what a payment would pay, oldest month first', () {
    final status = apartmentWork().statusOn(d('2026-11-28'));

    final all = status.effectOf(10000);
    expect(
      [for (final p in all.parts) (p.month, p.amount, p.left)],
      [(m('2026-10'), 500, 0), (m('2026-11'), 9500, 0)],
    );
    expect(all.ahead, 0);

    expect(status.effectOf(12000).ahead, 2000);

    final some = status.effectOf(300);
    expect(
      [for (final p in some.parts) (p.month, p.amount, p.left)],
      [(m('2026-10'), 300, 200)],
    );

    // Editing the 9,000 kr of 29 Sep: without it, October has nothing.
    final edited = status.effectOf(9000, replacing: 9000);
    expect(
      [for (final p in edited.parts) (p.month, p.amount, p.left)],
      [(m('2026-10'), 9000, 500)],
    );
  });

  test('a conversion is at its date\'s ECB rate, to the cent, either way', () {
    final euros = EcbConversion.of(
      875,
      FinanceCurrency.eur,
      FinanceCurrency.sek,
      rates(11.208),
    )!;
    expect(euros.amount, 9807);
    expect(euros.rate, 11.208);
    expect(euros.date, d('2026-11-27'));
    expect(euros.perEuro(FinanceCurrency.eur), 11.208);
    expect(euros.withAmount(1000).amount, 11208);

    final kronor = EcbConversion.of(
      5600,
      FinanceCurrency.sek,
      FinanceCurrency.eur,
      rates(11.208),
    )!;
    expect(kronor.amount, 499.64);
    expect(kronor.perEuro(FinanceCurrency.sek), closeTo(11.208, 1e-9));

    expect(
      EcbConversion.of(
        100,
        FinanceCurrency.sek,
        FinanceCurrency.eur,
        FxRates(
          date: d('2026-11-27'),
          perEuro: const {},
          fetchedAt: DateTime.utc(2026, 11, 28),
        ),
      ),
      isNull,
    );
  });

  test("the totals add every rent in the totals' currency at today's rate", () {
    final figures = RentFigures(
      currency: FinanceCurrency.sek,
      today: d('2026-11-28'),
      work: [apartmentWork(), studioWork],
      rates: rates(11),
    );
    final totals = figures.totals!;
    expect(totals.due, 37000 + 1200 * 11);
    expect(totals.paid, 27000 + 1600 * 11);
    expect(totals.unpaid, 10000);
    expect(totals.ahead, 400 * 11);
    expect(totals.monthDue, 9500 + 400 * 11);
    expect(figures.statusOf(2)!.rent.name, 'Studio');

    final waiting = RentFigures(
      currency: FinanceCurrency.sek,
      today: d('2026-11-28'),
      work: [apartmentWork(), studioWork],
      rates: null,
    );
    expect(waiting.missingRates, isTrue);
    expect(waiting.totals, isNull);
    expect(waiting.overviewSeries, isNull);
  });

  test('the series and years the charts draw', () {
    final series = RentSeries.ofRent(apartmentWork(), today: d('2026-11-28'));
    expect(series.rent, [
      (d('2026-08-01'), 9000),
      (d('2026-09-01'), 9000),
      (d('2026-10-01'), 9500),
      (d('2026-11-01'), 9500),
    ]);
    expect(series.paid, [
      (d('2026-07-28'), 9000),
      (d('2026-08-30'), 9000),
      (d('2026-09-29'), 9000),
    ]);
    expect(series.first, d('2026-07-28'));

    final years = rentYears(
      RentSeries.ofRent(studioWork, today: d('2027-03-01')),
    );
    expect(
      [for (final y in years) (y.year, y.rent, y.paid)],
      [(2027, 800, 0), (2026, 1600, 1600)],
    );
  });

  test('a new payment starts on the rent and currency of the latest one', () {
    final figures = RentFigures(
      currency: FinanceCurrency.sek,
      today: d('2026-11-28'),
      work: [apartmentWork(), studioWork],
      rates: rates(11),
    );
    expect(figures.lastPaid!.name, 'Studio');
    expect(apartmentWork().lastCurrency, FinanceCurrency.eur);
    expect(
      RentWork(
        rent: apartment,
        changes: const [],
        payments: const [],
      ).lastCurrency,
      FinanceCurrency.sek,
    );
  });
}
