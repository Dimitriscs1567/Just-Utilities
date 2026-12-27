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
  String? archived,
}) => Project(
  id: id,
  uuid: 'p$id',
  companyId: companyId,
  name: name,
  start: d(start),
  rate: rate,
  fixedPrice: price,
  archived: archived == null ? null : d(archived),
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

/// A payment, with [parts] (project id: amount) of it for projects.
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

List<String> namesOf(List<ProjectStatus> projects) => [
  for (final status in projects) status.project.name,
];

List<(int, double)> partsIn(Payment payment) => [
  for (final part in payment.projects) (part.projectId, part.amount),
];

List<(String, double)> choicesOf(PaymentPlan plan) => [
  for (final (status, left) in plan.choices) (status.project.name, left),
];

typedef Part = (
  String project,
  double amount, {
  double left,
  double ahead,
  bool picked,
});

Part part(
  String project,
  double amount, {
  double left = 0,
  double ahead = 0,
  bool picked = false,
}) => (project, amount, left: left, ahead: ahead, picked: picked);

List<Part> partsOf(List<PaymentPart> parts) => [
  for (final item in parts)
    part(
      item.project.name,
      item.amount,
      left: item.left,
      ahead: item.ahead,
      picked: item.picked,
    ),
];

final website = project(1, 'Website', '2026-01-10', price: 4000);
final app = project(2, 'App', '2026-02-01', rate: 60);
final support = project(3, 'Support', '2026-06-01', rate: 40);

/// Acme as in `seedProjects`: Website €4,000 fixed, App 14.5 h at €60 (€870),
/// Support 3.5 h at €40 (€140), and [payments] (by default €3,000 for
/// Website, then €1,500: €1,000 for Website and €500 for App). [projects]
/// takes the place of the three when given.
CompanyWork acmeWork({
  List<Payment>? payments,
  List<HoursEntry> extra = const [],
  List<Project>? projects,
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
    projects: projects ?? [support, website, app],
    entries: entries,
    payments:
        payments ??
        [
          pay('2026-03-01', 3000, parts: {1: 3000}),
          pay('2026-08-15', 1500, parts: {1: 1000, 2: 500}),
        ],
  ).single;
}

const today = LocalDate(2026, 11, 28);

void main() {
  test('money fills the prices in order, each up to its price', () {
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

  test('a payment pays the projects it belongs to; a company owes what they '
      'have left', () {
    final status = acmeWork().statusOn(today);
    expect(namesOf(status.projects), ['Website', 'App', 'Support']);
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
    expect(status.paidOfPrice, 4500);
    expect(status.owed, 510);
    expect(status.ahead, 0);
  });

  test("hours logged later don't move money between projects", () {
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
    ).statusOn(today);
    expect(paidOf(later), [
      ('Website', 4000.0, 0.0),
      ('App', 870.0, 300.0),
      ('Support', 130.0, 10.0),
    ]);
    expect(later.owed, 310);
  });

  test('what a project got beyond its price is paid ahead on it, for its '
      'next hours; it pays no other project', () {
    // App got €1,000, but costs €870 so far.
    final payments = [
      pay('2026-08-15', 1000, parts: {2: 1000}),
    ];
    final status = acmeWork(payments: payments).statusOn(today);
    expect(paidOf(status), [
      ('Website', 0.0, 4000.0),
      ('App', 1000.0, 0.0),
      ('Support', 0.0, 140.0),
    ]);
    expect(status.project(2)!.ahead, 130);
    expect(status.project(2)!.paidInFull, isTrue);
    expect(status.owed, 4140);
    expect(status.ahead, 130);
    expect(status.paidOfPrice, 870);
    expect(status.paidFraction, closeTo(870 / 5010, 1e-9));

    final later = acmeWork(
      payments: payments,
      extra: [entry(2, '2026-11-27', 5)],
    ).statusOn(today);
    expect(later.project(2)!.left, 170);
    expect(later.ahead, 0);
  });

  test('a project paid before it costs anything is paid ahead', () {
    final status = acmeWork(
      projects: [
        website,
        app,
        support,
        project(4, 'Shop', '2026-11-01', rate: 50),
      ],
      payments: [
        pay('2026-11-10', 250, parts: {4: 250}),
      ],
    ).statusOn(today).project(4)!;
    expect(status.price, 0);
    expect(status.ahead, 250);
    expect(status.paidInFull, isFalse);
    expect(status.paidFraction, 1);
  });

  test('payments of a company without projects wait, paid ahead', () {
    final work = companiesWork(
      companies: [acme],
      projects: const [],
      entries: const [],
      payments: [pay('2026-03-01', 3000)],
    ).single;
    expect(work.payments.single.waiting, 3000);
    final status = work.statusOn(today);
    expect(status.owed, 0);
    expect(status.ahead, 3000);
    expect(status.paidFraction, 1);
  });

  test('a fixed price is owed from its start date; hours and payments count '
      'on their day', () {
    final work = acmeWork();
    expect(work.statusOn(d('2026-01-09')).price, 0);
    expect(work.statusOn(d('2026-01-10')).price, 4000);
    final march = work.statusOn(d('2026-03-01'));
    expect(march.project(2)!.price, 480);
    expect(march.paid, 3000);
    expect(march.project(1)!.paid, 3000);
    expect(march.project(2)!.paid, 0);
  });

  test('a price is to the cent, as money is paid', () {
    // 1.25 h at €47.50 are €59.375.
    final consulting = project(5, 'Consulting', '2026-03-01', rate: 47.5);
    final status = companiesWork(
      companies: [acme],
      projects: [consulting],
      entries: [entry(5, '2026-03-02', 1.25)],
      payments: [
        pay('2026-04-01', 59.38, parts: {5: 59.38}),
      ],
    ).single.statusOn(today);
    expect(paidOf(status), [('Consulting', 59.38, 0.0)]);
    expect(status.projects.single.paidInFull, isTrue);
    expect(status.ahead, 0);
  });

  test('open and archived projects both count; the last archived is first', () {
    final status = acmeWork(
      projects: [
        project(
          1,
          'Website',
          '2026-01-10',
          price: 4000,
          archived: '2026-09-01',
        ),
        project(2, 'App', '2026-02-01', rate: 60),
        project(3, 'Support', '2026-06-01', rate: 40, archived: '2026-11-20'),
      ],
    ).statusOn(today);
    expect(namesOf(status.projects), ['Website', 'App', 'Support']);
    expect(namesOf(status.open), ['App']);
    expect(namesOf(status.archived), ['Support', 'Website']);
    expect(status.price, 5010);
    expect(status.owed, 510);
  });

  test("only an open project that's paid in full can be archived", () {
    bool canArchive(ProjectStatus status) => status.canArchive;
    final [websiteStatus, appStatus, _] = acmeWork().statusOn(today).projects;
    expect(canArchive(websiteStatus), isTrue);
    expect(canArchive(appStatus), isFalse);
    final others = acmeWork(
      projects: [
        project(
          1,
          'Website',
          '2026-01-10',
          price: 4000,
          archived: '2026-09-01',
        ),
        project(4, 'Shop', '2026-11-01', rate: 50),
      ],
    ).statusOn(today);
    // Archived already; no hours yet, so nothing is paid.
    expect(others.projects.map(canArchive), [false, false]);
  });

  test('a payment is locked by the archived projects it belongs to', () {
    final status = acmeWork(
      projects: [
        project(
          1,
          'Website',
          '2026-01-10',
          price: 4000,
          archived: '2026-09-01',
        ),
        app,
        support,
      ],
      payments: [
        pay('2026-03-01', 3000, parts: {1: 3000}),
        pay('2026-08-15', 1500, parts: {1: 1000, 2: 500}),
        pay('2026-11-10', 100, parts: {3: 100}),
      ],
    ).statusOn(today);
    expect(
      [
        for (final payment in status.payments)
          [for (final project in status.archivedOf(payment)) project.name],
      ],
      [
        ['Website'],
        ['Website'],
        <String>[],
      ],
    );
    expect([for (final p in status.paymentsOf(2)) p.amount], [1500]);
  });

  group('payments without a project are connected', () {
    test('to the oldest projects that still owe, the oldest payment first', () {
      final connected = connectWaiting(
        acmeWork(payments: [pay('2026-08-15', 1500), pay('2026-03-01', 3000)]),
      );
      expect([for (final p in connected) p.amount], [3000, 1500]);
      expect(connected.map(partsIn), [
        [(1, 3000.0)],
        [(1, 1000.0), (2, 500.0)],
      ]);
      expect(connected.map((payment) => payment.waiting), [0, 0]);
    });

    test("what's beyond everything owed stays on the last one it reaches, or "
        'on the newest', () {
      final connected = connectWaiting(
        acmeWork(payments: [pay('2026-03-01', 6000), pay('2026-08-15', 100)]),
      );
      expect(connected.map(partsIn), [
        [(1, 4000.0), (2, 870.0), (3, 1130.0)],
        [(3, 100.0)],
      ]);
    });

    test('beside the ones that are, which stay as they are', () {
      final connected = connectWaiting(
        acmeWork(
          payments: [
            pay('2026-03-01', 3900, parts: {1: 3900}),
            pay('2026-08-15', 600),
          ],
        ),
      );
      expect(partsIn(connected.single), [(1, 100.0), (2, 500.0)]);
    });

    test('to open projects only: they wait while there are none', () {
      Project archivedOn(Project project) =>
          project.archivedOn(d('2026-09-01'));
      final some = connectWaiting(
        acmeWork(
          projects: [archivedOn(website), app, support],
          payments: [pay('2026-08-15', 900)],
        ),
      );
      expect(partsIn(some.single), [(2, 870.0), (3, 30.0)]);
      expect(
        connectWaiting(
          acmeWork(
            projects: [archivedOn(website)],
            payments: [pay('2026-08-15', 900)],
          ),
        ),
        isEmpty,
      );
    });
  });

  group('a new payment', () {
    // Website is paid in full, App has €370 left and Support €140.
    final plan = PaymentPlan(acmeWork().statusOn(today), uuid: 'new');

    test('can go to the open projects that still owe, in start order', () {
      expect(plan.nothingOwed, isFalse);
      expect(choicesOf(plan), [('App', 370.0), ('Support', 140.0)]);
      expect(plan.saved, isEmpty);

      final archived = PaymentPlan(
        acmeWork(
          projects: [website, app.archivedOn(d('2026-09-01')), support],
          payments: const [],
        ).statusOn(today),
        uuid: 'new',
      );
      expect(choicesOf(archived), [('Website', 4000.0), ('Support', 140.0)]);
    });

    test('goes to the oldest by itself', () {
      expect(partsOf(plan.split(300, const [])), [part('App', 300, left: 70)]);
      expect(partsOf(plan.split(400, const [])), [
        part('App', 370),
        part('Support', 30, left: 110),
      ]);
    });

    test('goes first to the ones picked, in the order they were', () {
      expect(partsOf(plan.split(300, [3])), [
        part('Support', 140, picked: true),
        part('App', 160, left: 210),
      ]);
      expect(partsOf(plan.split(300, [3, 2])), [
        part('Support', 140, picked: true),
        part('App', 160, left: 210, picked: true),
      ]);
      // It doesn't reach the second.
      expect(partsOf(plan.split(300, [2, 3])), [
        part('App', 300, left: 70, picked: true),
        part('Support', 0, left: 140, picked: true),
      ]);
    });

    test("is paid ahead on the last one it reaches, beyond everything that's "
        'owed', () {
      expect(partsOf(plan.split(1000, const [])), [
        part('App', 370),
        part('Support', 630, ahead: 490),
      ]);
      expect(partsOf(plan.split(1000, [3])), [
        part('Support', 140, picked: true),
        part('App', 860, ahead: 490),
      ]);
      expect(partsOf(plan.split(1000, [2, 3])), [
        part('App', 370, picked: true),
        part('Support', 630, ahead: 490, picked: true),
      ]);
    });

    test('when nothing is owed, is paid ahead on the newest or on the one '
        'picked', () {
      final paid = PaymentPlan(
        acmeWork(
          payments: [
            pay('2026-03-01', 4000, parts: {1: 4000}),
            pay('2026-08-15', 1140, parts: {2: 1000, 3: 140}),
          ],
        ).statusOn(today),
        uuid: 'new',
      );
      expect(paid.nothingOwed, isTrue);
      expect(choicesOf(paid), [
        ('Website', 0.0),
        ('App', 0.0),
        ('Support', 0.0),
      ]);
      expect(partsOf(paid.split(250, const [])), [
        part('Support', 250, ahead: 250),
      ]);
      // App is €130 ahead already.
      expect(partsOf(paid.split(250, [2])), [
        part('App', 250, ahead: 380, picked: true),
      ]);
      expect(partsOf(paid.split(250, [1, 2])), [
        part('Website', 250, ahead: 250, picked: true),
        part('App', 0, ahead: 130, picked: true),
      ]);
    });

    test('pays exactly what the company shows once it is saved', () {
      for (final (amount, picked) in [
        (300.0, <int>[]),
        (300.0, [3]),
        (300.0, [3, 2]),
        (1000.0, <int>[]),
        (1000.0, [3]),
        (1000.0, [2, 3]),
      ]) {
        final parts = plan.split(amount, picked);
        final saved = acmeWork(
          payments: [
            ...plan.status.payments,
            pay(
              '2026-11-28',
              amount,
              parts: {for (final part in parts) part.project.id!: part.amount},
            ),
          ],
        );
        expect(saved.payments.last.waiting, 0);
        final status = saved.statusOn(today);
        for (final part in parts) {
          final project = status.project(part.project.id!)!;
          final reason = '$amount for $picked: ${part.project.name}';
          expect(project.left, part.left, reason: reason);
          expect(project.ahead, part.ahead, reason: reason);
        }
        expect(status.paid, 4500 + amount);
      }
    });

    test('splits to the cent', () {
      // 1.25 h at €47.50 are €59.375, so €59.38.
      final consulting = project(5, 'Consulting', '2026-03-01', rate: 47.5);
      final status = companiesWork(
        companies: [acme],
        projects: [consulting, support],
        entries: [entry(5, '2026-03-02', 1.25), entry(3, '2026-06-02', 10)],
        payments: const [],
      ).single.statusOn(today);
      final plan = PaymentPlan(status, uuid: 'new');
      expect(partsOf(plan.split(100.1, const [])), [
        part('Consulting', 59.38),
        part('Support', 40.72, left: 359.28),
      ]);
    });
  });

  group('an edited payment', () {
    final first = pay('2026-03-01', 3000, parts: {1: 3000});
    final second = pay('2026-08-15', 1500, parts: {1: 1000, 2: 500});
    final status = acmeWork(payments: [first, second]).statusOn(today);

    test('can go to what the other payments leave owed; its projects are '
        'picked', () {
      final plan = PaymentPlan(status, uuid: second.uuid);
      expect(choicesOf(plan), [
        ('Website', 1000.0),
        ('App', 870.0),
        ('Support', 140.0),
      ]);
      expect(partsOf(plan.saved), [
        part('Website', 1000, picked: true),
        part('App', 500, left: 370, picked: true),
      ]);
      expect(partsOf(plan.split(1600, [1, 2])), [
        part('Website', 1000, picked: true),
        part('App', 600, left: 270, picked: true),
      ]);

      expect(choicesOf(PaymentPlan(status, uuid: first.uuid)), [
        ('Website', 3000.0),
        ('App', 370.0),
        ('Support', 140.0),
      ]);
    });

    test('still lists the projects it belongs to when they owe nothing', () {
      final payment = pay('2026-08-15', 500, parts: {3: 500});
      final plan = PaymentPlan(
        companiesWork(
          companies: [acme],
          projects: [website, app, support],
          entries: [entry(3, '2026-06-02', 5)],
          payments: [
            pay('2026-07-01', 200, parts: {3: 200}),
            payment,
          ],
        ).single.statusOn(today),
        uuid: payment.uuid,
      );
      // App costs nothing yet and isn't its project.
      expect(choicesOf(plan), [('Website', 4000.0), ('Support', 0.0)]);
      expect(partsOf(plan.saved), [
        part('Support', 500, ahead: 500, picked: true),
      ]);
    });
  });

  test("a payment without a project's part gets smaller, or goes with it", () {
    final shared = pay('2026-08-15', 1500, parts: {1: 1000, 2: 500});
    expect(shared.without(2)!.amount, 1000);
    expect(partsIn(shared.without(2)!), [(1, 1000.0)]);
    expect(shared.without(2)!.uuid, shared.uuid);
    expect(shared.without(3), shared);
    expect(pay('2026-08-15', 500, parts: {2: 500}).without(2), isNull);
  });

  test('a payment moves with its project, or is split when it is shared', () {
    final own = pay('2026-08-15', 500, parts: {2: 500});
    final (stays: nothing, goes: all) = own.movedWith(2, companyId: 7);
    expect(nothing, isNull);
    expect(all, own.copyWith(companyId: 7));

    final shared = pay('2026-08-15', 1500, parts: {1: 1000, 2: 500});
    final (:stays, :goes) = shared.movedWith(2, companyId: 7);
    expect(stays, shared.without(2));
    expect(goes.id, isNull);
    expect(goes.uuid, isNot(shared.uuid));
    expect((goes.companyId, goes.date, goes.amount), (7, shared.date, 500.0));
    expect(partsIn(goes), [(2, 500.0)]);
  });

  test("a project's parts of the payments over time", () {
    final series = ProjectsSeries.ofProject(acmeWork(), app);
    expect(series.paid, [(d('2026-08-15'), 500.0)]);
    expect(series.hours.length, 4);
    expect(series.earned.first, (d('2026-02-03'), 300.0));
  });

  test('a series in another currency: its money converted, its hours as '
      'they are', () {
    final ofProject = ProjectsSeries.ofProject(acmeWork(), app, factor: 11);
    expect(ofProject.paid, [(d('2026-08-15'), 5500.0)]);
    expect(ofProject.earned.first, (d('2026-02-03'), 3300.0));
    expect(ofProject.hours.first, (d('2026-02-03'), 5.0));

    final ofCompany = ProjectsSeries.ofCompany(acmeWork(), factor: 11);
    expect(ofCompany.earned.where((e) => e.$1 == d('2026-01-10')).single, (
      d('2026-01-10'),
      44000.0,
    ));
    expect(ofCompany.paid, [
      (d('2026-03-01'), 33000.0),
      (d('2026-08-15'), 16500.0),
    ]);
    expect(ofCompany.hours, ProjectsSeries.ofCompany(acmeWork()).hours);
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

  test('hours are logged next on the open project logged on last', () {
    ProjectsFigures figures(List<int> archived) => ProjectsFigures(
      currency: FinanceCurrency.eur,
      today: today,
      work: [
        acmeWork(
          projects: [
            for (final project in [website, app, support])
              archived.contains(project.id)
                  ? project.archivedOn(today)
                  : project,
          ],
        ),
      ],
      rates: null,
    );
    expect(figures([]).lastLogged()!.name, 'Support');
    expect(figures([3]).lastLogged()!.name, 'App');
    // Without any hours, the oldest.
    expect(figures([2, 3]).lastLogged()!.name, 'Website');
    expect(figures([1, 2, 3]).lastLogged(), isNull);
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
        ...acmeWork().payments,
        pay('2026-10-01', 1000, companyId: 2, parts: {4: 1000}),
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
