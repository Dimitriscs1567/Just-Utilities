import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/projects/company.dart';
import 'package:just_utilities/src/models/projects/hours_entry.dart';
import 'package:just_utilities/src/models/projects/payment.dart';
import 'package:just_utilities/src/models/projects/project.dart';
import 'package:just_utilities/src/models/projects/projects_math.dart';
import 'package:just_utilities/src/models/shared/dated_amounts.dart';
import 'package:just_utilities/src/models/shared/fill_in_order.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/fx_rates.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/shared/year_month.dart';

LocalDate d(String date) => LocalDate.parse(date);

const acme = Company(
  id: 1,
  uuid: 'c1',
  name: 'Acme',
  currency: FinanceCurrency.eur,
);

Project project(
  int id,
  String name,
  String start, {
  double? rate,
  double? price,
  int companyId = 1,
}) => Project(
  id: id,
  uuid: 'p$id',
  companyId: companyId,
  name: name,
  start: d(start),
  rate: rate,
  fixedPrice: price,
);

var _entryId = 0;

HoursEntry entry(int projectId, String date, double hours) => HoursEntry(
  id: ++_entryId,
  uuid: 'h$_entryId',
  projectId: projectId,
  date: d(date),
  hours: hours,
  task: 'Work',
);

var _paymentId = 0;

/// A payment, for the projects of [parts] (id: amount) when given.
Payment pay(
  String date,
  double amount, {
  int companyId = 1,
  Map<int, double> parts = const {},
}) => Payment(
  id: ++_paymentId,
  uuid: 'pay$_paymentId',
  companyId: companyId,
  date: d(date),
  amount: amount,
  projects: [
    for (final MapEntry(key: id, value: amount) in parts.entries)
      PaymentProject(projectId: id, amount: amount),
  ],
);

/// Each project's name with what's paid of it and left on it.
List<(String, double, double)> paidOf(CompanyStatus status) => [
  for (final p in status.projects) (p.project.name, p.paid, p.left),
];

List<(String, double)> choicesOf(PaymentPlan plan) => [
  for (final (project, left) in plan.choices) (project.name, left),
];

List<(int, double)> splitOf(
  PaymentPlan plan,
  double amount,
  List<int> picked,
) => [for (final p in plan.split(amount, picked)) (p.projectId, p.amount)];

List<(String, double, double)> partsOf(List<PaymentPart> parts) => [
  for (final part in parts) (part.project.name, part.amount, part.left),
];

final website = project(1, 'Website', '2026-01-10', price: 4000);
final app = project(2, 'App', '2026-02-01', rate: 60);
final support = project(3, 'Support', '2026-06-01', rate: 40);

/// Acme as in `seedProjects`: Website €4,000 fixed, App 14.5 h at €60 (€870),
/// Support 3.5 h at €40 (€140), and [payments] (€3,000 and €1,500 by
/// default).
CompanyWork acmeWork({
  List<Payment>? payments,
  List<HoursEntry> extra = const [],
}) {
  final entries = [
    entry(2, '2026-02-03', 5),
    entry(2, '2026-02-10', 3),
    entry(2, '2026-03-05', 4),
    entry(2, '2026-07-20', 2.5),
    entry(3, '2026-06-02', 2),
    entry(3, '2026-11-20', 1.5),
    ...extra,
  ];
  return companiesWork(
    companies: [acme],
    projects: [support, website, app],
    entries: entries,
    payments: payments ?? [pay('2026-03-01', 3000), pay('2026-08-15', 1500)],
  ).single;
}

const today = LocalDate(2026, 11, 28);

void main() {
  test('payments fill the prices in order, each up to its price', () {
    expect(fillInOrder([5000, 7000, 2950], 11000), [5000, 6000, 0]);
    expect(fillInOrder([100, 50], 500), [100, 50]);
    expect(fillInOrder([100, 0, 50], 120), [100, 0, 20]);
  });

  test('projects are in start order, the one added first on the same day', () {
    final a = project(5, 'A', '2026-03-01', rate: 1);
    final b = project(4, 'B', '2026-03-01', rate: 1);
    final c = project(6, 'C', '2026-01-01', rate: 1);
    expect(
      [
        for (final p in inStartOrder([a, b, c])) p.name,
      ],
      ['C', 'B', 'A'],
    );
  });

  test("a company's payments fill its projects in start order", () {
    final status = acmeWork().statusOn(today);
    expect(
      [for (final p in status.projects) p.project.name],
      ['Website', 'App', 'Support'],
    );
    final [websiteStatus, appStatus, supportStatus] = status.projects;
    expect(websiteStatus.paidInFull, isTrue);
    expect(appStatus.hours, 14.5);
    expect(appStatus.price, 870);
    expect(appStatus.paid, 500);
    expect(appStatus.left, 370);
    expect(supportStatus.price, 140);
    expect(supportStatus.left, 140);
    expect(status.price, 5010);
    expect(status.paid, 4500);
    expect(status.owed, 510);
    expect(status.ahead, 0);
  });

  test('hours logged later on an older project take money back from newer '
      'ones', () {
    final payments = [pay('2026-03-01', 3000), pay('2026-08-15', 2000)];
    final before = acmeWork(payments: payments).statusOn(today);
    expect(before.project(2)!.paidInFull, isTrue);
    expect(before.project(3)!.paid, 130);

    final after = acmeWork(
      payments: payments,
      extra: [entry(2, '2026-11-27', 5)],
    ).statusOn(today);
    expect(after.project(2)!.price, 1170);
    expect(after.project(2)!.paid, 1000);
    expect(after.project(3)!.paid, 0);
    expect(after.owed, 310);
  });

  test('money beyond every price is paid ahead', () {
    final status = acmeWork(payments: [pay('2026-03-01', 5500)])
        .statusOn(today);
    expect(status.owed, 0);
    expect(status.ahead, 490);
    expect(status.paidFraction, 1);
  });

  test('a fixed price is owed from its start date; hours count on their '
      'day', () {
    final work = acmeWork();
    expect(work.statusOn(d('2026-01-09')).price, 0);
    expect(work.statusOn(d('2026-01-10')).price, 4000);
    final march = work.statusOn(d('2026-03-01'));
    expect(march.project(2)!.price, 480);
    expect(march.paid, 3000);
    expect(march.project(1)!.paid, 3000);
    expect(march.project(2)!.paid, 0);
  });

  test('money for a project pays it first; the rest fills the projects in '
      'start order', () {
    final status = acmeWork(
      payments: [
        pay('2026-03-01', 3000),
        pay('2026-08-15', 1500, parts: {3: 140}),
      ],
    ).statusOn(today);
    // Support, the newest, is paid; €4,360 is left for the oldest.
    expect(paidOf(status), [
      ('Website', 4000.0, 0.0),
      ('App', 360.0, 510.0),
      ('Support', 140.0, 0.0),
    ]);
    // What the company owes doesn't depend on what its payments are for.
    expect(status.owed, 510);
    expect(status.ahead, 0);
  });

  test("hours logged later don't move money that's for a project", () {
    final payments = [
      pay('2026-03-01', 4000, parts: {1: 4000}),
      pay('2026-08-15', 1000, parts: {2: 870, 3: 130}),
    ];
    expect(paidOf(acmeWork(payments: payments).statusOn(today)), [
      ('Website', 4000.0, 0.0),
      ('App', 870.0, 0.0),
      ('Support', 130.0, 10.0),
    ]);
    final later = acmeWork(
      payments: payments,
      extra: [entry(2, '2026-11-27', 5)],
    );
    expect(paidOf(later.statusOn(today)), [
      ('Website', 4000.0, 0.0),
      ('App', 870.0, 300.0),
      ('Support', 130.0, 10.0),
    ]);
  });

  test('what a project got beyond its price pays the oldest, until it costs '
      'more again', () {
    // App got €1,000, but costs €870 so far.
    final payments = [
      pay('2026-08-15', 1000, parts: {2: 1000}),
    ];
    expect(paidOf(acmeWork(payments: payments).statusOn(today)), [
      ('Website', 130.0, 3870.0),
      ('App', 870.0, 0.0),
      ('Support', 0.0, 140.0),
    ]);
    final later = acmeWork(
      payments: payments,
      extra: [entry(2, '2026-11-27', 5)],
    );
    expect(paidOf(later.statusOn(today)), [
      ('Website', 0.0, 4000.0),
      ('App', 1000.0, 170.0),
      ('Support', 0.0, 140.0),
    ]);
  });

  group('a new payment', () {
    // Website is paid in full, App has €370 left and Support €140.
    final plan = PaymentPlan(acmeWork().statusOn(today), uuid: 'new');

    test('can be for the projects that still owe, in start order', () {
      expect(choicesOf(plan), [('App', 370.0), ('Support', 140.0)]);
    });

    test('without a project pays the oldest first, and what is ahead', () {
      final small = plan.effectOf(300, const []);
      expect(small.picked, isEmpty);
      expect(small.rest, 300);
      expect(partsOf(small.oldest), [('App', 300.0, 70.0)]);
      expect(small.ahead, 0);

      final large = plan.effectOf(1000, const []);
      expect(partsOf(large.oldest), [
        ('App', 370.0, 0.0),
        ('Support', 140.0, 0.0),
      ]);
      expect(large.ahead, 490);
    });

    test('for a project gives it what it has left; the rest pays the '
        'oldest', () {
      expect(splitOf(plan, 300, [3]), [(3, 140.0)]);
      final effect = plan.effectOf(300, plan.split(300, [3]));
      expect(partsOf(effect.picked), [('Support', 140.0, 0.0)]);
      expect(effect.rest, 160);
      expect(partsOf(effect.oldest), [('App', 160.0, 210.0)]);
      expect(effect.ahead, 0);
    });

    test('goes on to the next project picked, in the order they were', () {
      expect(splitOf(plan, 300, [3, 2]), [(3, 140.0), (2, 160.0)]);
      expect(splitOf(plan, 300, [2, 3]), [(2, 300.0), (3, 0.0)]);
      final effect = plan.effectOf(300, plan.split(300, [3, 2]));
      expect(partsOf(effect.picked), [
        ('Support', 140.0, 0.0),
        ('App', 160.0, 210.0),
      ]);
      expect(effect.rest, 0);
      expect(effect.oldest, isEmpty);
    });

    test('pays exactly what the company shows once it is saved', () {
      for (final (amount, picked) in [
        (300.0, <int>[]),
        (300.0, [3]),
        (300.0, [3, 2]),
        (1000.0, [3]),
        (1000.0, [2, 3]),
      ]) {
        final parts = plan.split(amount, picked);
        final effect = plan.effectOf(amount, parts);
        final saved = acmeWork(
          payments: [
            ...plan.status.payments,
            pay('2026-11-28', amount).copyWith(projects: parts),
          ],
        ).statusOn(today);
        for (final part in [...effect.picked, ...effect.oldest]) {
          expect(
            saved.project(part.project.id!)!.left,
            part.left,
            reason: '$amount for $picked: ${part.project.name}',
          );
        }
        expect(saved.ahead, effect.ahead, reason: '$amount for $picked');
      }
    });

    test('splits to the cent', () {
      // 1.25 h at €47.50 are €59.375.
      final consulting = project(5, 'Consulting', '2026-03-01', rate: 47.5);
      final status = companiesWork(
        companies: [acme],
        projects: [consulting, support],
        entries: [entry(5, '2026-03-02', 1.25), entry(3, '2026-06-02', 10)],
        payments: const [],
      ).single.statusOn(today);
      final plan = PaymentPlan(status, uuid: 'new');
      expect(splitOf(plan, 100.1, [5, 3]), [(5, 59.38), (3, 40.72)]);
      final effect = plan.effectOf(100.1, plan.split(100.1, [5, 3]));
      expect(effect.picked.first.left, 0);
      expect(effect.rest, 0);
      expect(effect.oldest, isEmpty);
    });

    test("doesn't pay another project the part of a cent its rounding "
        'adds', () {
      // €59.38 for the €59.375 of Consulting, which is newer than App.
      final consulting = project(5, 'Consulting', '2026-03-01', rate: 47.5);
      final status = companiesWork(
        companies: [acme],
        projects: [app, consulting],
        entries: [entry(2, '2026-02-03', 5), entry(5, '2026-03-02', 1.25)],
        payments: [
          pay('2026-04-01', 59.38, parts: {5: 59.38}),
        ],
      ).single.statusOn(today);
      expect(paidOf(status), [
        ('App', 0.0, 300.0),
        ('Consulting', 59.375, 0.0),
      ]);
    });
  });

  group('an edited payment', () {
    test('keeps its place: later money without a project comes after it', () {
      final first = pay('2026-03-01', 3000);
      final second = pay('2026-08-15', 1500);
      final status = acmeWork(payments: [first, second]).statusOn(today);

      // Without the first payment, the second would pay Website; it's still
      // what the first can be for.
      final plan = PaymentPlan(status, uuid: first.uuid);
      expect(choicesOf(plan), [
        ('Website', 4000.0),
        ('App', 870.0),
        ('Support', 140.0),
      ]);
      expect(partsOf(plan.effectOf(3000, const []).oldest), [
        ('Website', 3000.0, 0.0),
      ]);
      // For App and Support instead, €1,990 is over for Website, which gets
      // the second payment's €1,500 too.
      final effect = plan.effectOf(3000, plan.split(3000, [2, 3]));
      expect(partsOf(effect.picked), [
        ('App', 870.0, 0.0),
        ('Support', 140.0, 0.0),
      ]);
      expect(partsOf(effect.oldest), [('Website', 1990.0, 510.0)]);

      // The second comes after the first.
      final later = PaymentPlan(status, uuid: second.uuid);
      expect(choicesOf(later), [
        ('Website', 1000.0),
        ('App', 870.0),
        ('Support', 140.0),
      ]);
      expect(partsOf(later.effectOf(1600, const []).oldest), [
        ('Website', 1000.0, 0.0),
        ('App', 600.0, 270.0),
      ]);
    });

    test("isn't offered what other payments are for", () {
      final first = pay('2026-03-01', 3000);
      final second = pay('2026-08-15', 1500, parts: {2: 870, 3: 100});
      final plan = PaymentPlan(
        acmeWork(payments: [first, second]).statusOn(today),
        uuid: first.uuid,
      );
      expect(choicesOf(plan), [('Website', 4000.0), ('Support', 40.0)]);
    });

    test('still lists the projects it is for when they owe nothing', () {
      final payment = pay('2026-08-15', 500, parts: {3: 500});
      final plan = PaymentPlan(
        companiesWork(
          companies: [acme],
          projects: [website, support],
          entries: const [],
          payments: [payment],
        ).single.statusOn(today),
        uuid: payment.uuid,
      );
      expect(choicesOf(plan), [('Website', 4000.0), ('Support', 0.0)]);
      final effect = plan.effectOf(500, payment.projects);
      expect(partsOf(effect.picked), [('Support', 500.0, 0.0)]);
      expect(partsOf(effect.oldest), [('Website', 500.0, 3500.0)]);
    });
  });

  test("a project's part of the payments over time", () {
    final series = ProjectsSeries.ofProject(acmeWork(), app);
    expect(series.paid, [(d('2026-08-15'), 500.0)]);
    expect(series.hours.length, 4);
    expect(series.earned.first, (d('2026-02-03'), 300.0));

    // A payment for it counts from its day, up to what it cost by then: on
    // 1 Mar App cost €480, and its next €240 came on 5 Mar.
    final own = ProjectsSeries.ofProject(
      acmeWork(
        payments: [
          pay('2026-03-01', 700, parts: {2: 700}),
        ],
      ),
      app,
    );
    expect(own.paid, [(d('2026-03-01'), 480.0), (d('2026-03-05'), 220.0)]);
  });

  test("a company's series: fixed prices on their start date", () {
    final series = ProjectsSeries.ofCompany(acmeWork());
    expect(series.earned.where((e) => e.$1 == d('2026-01-10')).single.$2, 4000);
    expect(series.paid, [(d('2026-03-01'), 3000.0), (d('2026-08-15'), 1500.0)]);
    expect(series.first, d('2026-01-10'));
  });

  test('a running total makes steps from the period start to today', () {
    final events = [
      (d('2026-03-01'), 3000.0),
      (d('2026-08-15'), 1500.0),
      (d('2026-08-15'), 100.0),
    ];
    expect(runningTotal(events, from: null, today: d('2026-09-01')), [
      (d('2026-02-28'), 0.0),
      (d('2026-03-01'), 3000.0),
      (d('2026-08-14'), 3000.0),
      (d('2026-08-15'), 4600.0),
      (d('2026-09-01'), 4600.0),
    ]);
    expect(runningTotal(events, from: d('2026-06-01'), today: today), [
      (d('2026-06-01'), 3000.0),
      (d('2026-08-14'), 3000.0),
      (d('2026-08-15'), 4600.0),
      (today, 4600.0),
    ]);
    expect(runningTotal(const [], from: null, today: today), isEmpty);
  });

  test('monthly totals have every month, empty ones at 0', () {
    final series = ProjectsSeries.ofCompany(acmeWork());
    final months = monthlyTotals(
      series.hours,
      const YearMonth(2026, 2),
      const YearMonth(2026, 7),
    );
    expect(months, [
      (const YearMonth(2026, 2), 8.0),
      (const YearMonth(2026, 3), 4.0),
      (const YearMonth(2026, 4), 0.0),
      (const YearMonth(2026, 5), 0.0),
      (const YearMonth(2026, 6), 2.0),
      (const YearMonth(2026, 7), 2.5),
    ]);
  });

  test('yearly totals and hours by project', () {
    final work = acmeWork(extra: [entry(2, '2025-12-01', 1)]);
    final years = yearlyTotals(ProjectsSeries.ofCompany(work));
    expect([for (final y in years) y.year], [2026, 2025]);
    expect(years.first.hours, 18);
    expect(years.first.earned, 4000 + 14.5 * 60 + 140);
    expect(years.first.paid, 4500);
    expect(years.last.earned, 60);

    final shares = hoursByProject(
      ProjectsSeries.ofCompany(work),
      d('2026-06-01'),
    );
    expect(
      [for (final (p, h) in shares) (p.name, h)],
      [('Support', 3.5), ('App', 2.5)],
    );
  });

  test('the overview converts each company at today\'s rate', () {
    const nordic = Company(
      id: 2,
      uuid: 'c2',
      name: 'Nordic AB',
      currency: FinanceCurrency.sek,
    );
    final shop = project(4, 'Shop', '2026-09-01', rate: 500, companyId: 2);
    final work = companiesWork(
      companies: [acme, nordic],
      projects: [website, app, support, shop],
      entries: [
        ...acmeWork().entries.values.expand((list) => list),
        entry(4, '2026-09-02', 4),
        entry(4, '2026-11-25', 2),
      ],
      payments: [
        pay('2026-03-01', 3000),
        pay('2026-08-15', 1500),
        pay('2026-10-01', 1000, companyId: 2),
      ],
    );
    final rates = FxRates(
      date: d('2026-11-27'),
      perEuro: const {'SEK': 11},
      fetchedAt: DateTime.utc(2026, 11, 27),
    );
    final figures = ProjectsFigures(
      currency: FinanceCurrency.eur,
      today: today,
      work: work,
      rates: rates,
    );
    final totals = figures.totals!;
    expect(totals.owed, closeTo(510 + 2000 / 11, 1e-9));
    expect(totals.earned, closeTo(5010 + 3000 / 11, 1e-9));
    expect(totals.paid, closeTo(4500 + 1000 / 11, 1e-9));
    expect(totals.monthHours, 3.5);
    expect(totals.monthEarned, closeTo(60 + 1000 / 11, 1e-9));
    expect(figures.lastLogged()!.name, 'Shop');
    expect(figures.lastLogged(companyId: 1)!.name, 'Support');

    final noRate = ProjectsFigures(
      currency: FinanceCurrency.eur,
      today: today,
      work: work,
      rates: null,
    );
    expect(noRate.missingRates, isTrue);
    expect(noRate.totals, isNull);
    expect(noRate.overviewSeries, isNull);
    expect(noRate.companyStatus(2)!.owed, 2000);
  });
}
