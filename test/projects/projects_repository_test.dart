import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/projects/payment.dart';
import 'package:just_utilities/src/models/projects/project.dart';
import 'package:just_utilities/src/models/projects/projects_backup.dart';
import 'package:just_utilities/src/models/projects/projects_chart.dart';
import 'package:just_utilities/src/models/projects/projects_settings.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/repositories/finances/finances_repository.dart';
import 'package:just_utilities/src/repositories/projects/projects_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';

import '../support/finances_seed.dart';
import '../support/projects_seed.dart';

Future<AppDatabase> openDevice() async {
  final db = await MemoryDatabases().open('device.db');
  addTearDown(db.close);
  return db;
}

/// [company]'s payments: each one's amount, and its parts by project id.
List<List<Object>> paymentsOf(ProjectsData data, int company) => [
  for (final payment in data.payments)
    if (payment.companyId == company)
      [
        payment.amount,
        {for (final part in payment.projects) part.projectId: part.amount},
      ],
];

void main() {
  test('everything is read back: projects and payments by their company, '
      'hours by date', () async {
    final db = await openDevice();
    await seedProjects(
      charts: {
        const ProjectsScope.overview(): [ProjectsChartKind.earnedAndPaid],
        const ProjectsScope.project(2): [ProjectsChartKind.hoursPerMonth],
      },
    )(db);
    final data = await ProjectsRepository(db).data();
    expect([for (final c in data.companies) c.name], ['Acme', 'Nordic AB']);
    expect(
      [for (final p in data.projects) (p.id, p.name, p.companyId)],
      [(1, 'Website', 1), (2, 'App', 1), (3, 'Support', 1), (4, 'Shop', 2)],
    );
    expect(data.projects.first.fixedPrice, 4000);
    expect(data.projects[1].rate, 60);
    expect(data.entries.first.task, 'Sign-in screen');
    expect(
      data.entries.map((e) => e.date.toString()).toList(),
      orderedEquals([...data.entries.map((e) => e.date.toString())]..sort()),
    );
    expect([for (final p in data.payments) p.amount], [3000, 1500, 1000]);
    expect(data.charts.keys, {
      const ProjectsScope.overview(),
      const ProjectsScope.project(2),
    });
    expect(
      data.settings,
      const ProjectsSettings(currency: FinanceCurrency.eur),
    );
  });

  test('deleting a project deletes its hours and its charts', () async {
    final db = await openDevice();
    await seedProjects(
      charts: {
        const ProjectsScope.project(2): [ProjectsChartKind.hoursPerMonth],
        const ProjectsScope.project(3): [ProjectsChartKind.hoursPerMonth],
      },
    )(db);
    final repository = ProjectsRepository(db);
    await repository.deleteProject(2);
    final data = await repository.data();
    expect(
      [for (final p in data.projects) p.name],
      ['Website', 'Support', 'Shop'],
    );
    expect(data.entries.where((e) => e.projectId == 2), isEmpty);
    expect(data.entries, hasLength(4));
    expect(data.charts.keys, [const ProjectsScope.project(3)]);
  });

  test("a payment's projects are read back in their order", () async {
    final db = await openDevice();
    await seedProjects()(db);
    final repository = ProjectsRepository(db);
    final saved = await repository.savePayment(
      payment(1, '2026-11-28', 300, parts: {3: 140, 2: 160}),
    );
    expect((await repository.data()).payments.last, saved);
    expect(saved.projects, const [
      PaymentProject(projectId: 3, amount: 140),
      PaymentProject(projectId: 2, amount: 160),
    ]);
  });

  test('deleting a project deletes what was paid for it: its payments, and '
      'its part of the ones it shares; a new project with its id starts '
      'without them', () async {
    final db = await openDevice();
    await seedProjects(nordic: false)(db);
    final repository = ProjectsRepository(db);
    await repository.savePayment(payment(1, '2026-11-27', 50, parts: {3: 50}));
    await repository.savePayment(
      payment(1, '2026-11-28', 300, parts: {3: 90, 2: 210}),
    );
    await repository.deleteProject(3);
    expect(paymentsOf(await repository.data(), 1), [
      [
        3000.0,
        {1: 3000.0},
      ],
      [
        1500.0,
        {1: 1000.0, 2: 500.0},
      ],
      [
        210.0,
        {2: 210.0},
      ],
    ]);

    final added = await repository.saveProject(
      hourly(1, 'Maintenance', '2026-11-01', 50),
    );
    expect(
      (await repository.data()).payments.map(
        (payment) => payment.partOf(added.id!),
      ),
      everyElement(0),
    );
  });

  test('a project moved to another company takes its payments along, and its '
      'part of the ones it shares; other edits leave them', () async {
    final db = await openDevice();
    await seedProjects()(db);
    final repository = ProjectsRepository(db);
    final own = await repository.savePayment(
      payment(1, '2026-11-27', 50, parts: {3: 50}),
    );
    final shared = await repository.savePayment(
      payment(1, '2026-11-28', 300, parts: {3: 90, 2: 210}),
    );
    final before = await repository.data();
    final support = before.projects.firstWhere((project) => project.id == 3);
    Project edited({required int companyId}) => Project(
      id: support.id,
      uuid: support.uuid,
      companyId: companyId,
      name: 'Helpdesk',
      start: support.start,
      rate: support.rate,
    );

    await repository.saveProject(edited(companyId: 1));
    expect((await repository.data()).payments, before.payments);

    await repository.saveProject(edited(companyId: 2));
    final data = await repository.data();
    expect(data.projects.firstWhere((p) => p.id == 3).companyId, 2);
    expect(paymentsOf(data, 1), [
      [
        3000.0,
        {1: 3000.0},
      ],
      [
        1500.0,
        {1: 1000.0, 2: 500.0},
      ],
      [
        210.0,
        {2: 210.0},
      ],
    ]);
    expect(paymentsOf(data, 2), [
      [
        1000.0,
        {4: 1000.0},
      ],
      [
        50.0,
        {3: 50.0},
      ],
      [
        90.0,
        {3: 90.0},
      ],
    ]);
    // The one that moved is the same payment; of the shared one, what
    // stayed is, and what moved is new, on the same day.
    Payment paid(int company, double amount) => data.payments.firstWhere(
      (payment) => payment.companyId == company && payment.amount == amount,
    );
    expect(paid(2, 50).uuid, own.uuid);
    expect(paid(1, 210).uuid, shared.uuid);
    expect(paid(2, 90).uuid, isNot(shared.uuid));
    expect(paid(2, 90).date, shared.date);
    expect({for (final p in data.payments) p.uuid}, hasLength(6));
  });

  test('payments that waited for a project go to the first one their company '
      'gets, added or moved there', () async {
    final db = await openDevice();
    await seedProjects(nordic: false)(db);
    final repository = ProjectsRepository(db);
    final solo = (await repository.saveCompany(company('Solo'))).id!;
    final other = (await repository.saveCompany(company('Other'))).id!;
    for (final id in [solo, other]) {
      await repository.savePayment(payment(id, '2026-09-01', 500));
      await repository.savePayment(payment(id, '2026-10-01', 300));
    }

    final added = await repository.saveProject(
      hourly(solo, 'Shop', '2026-09-01', 50),
    );
    expect(paymentsOf(await repository.data(), solo), [
      [
        500.0,
        {added.id!: 500.0},
      ],
      [
        300.0,
        {added.id!: 300.0},
      ],
    ]);

    final support = (await repository.data()).projects.firstWhere(
      (project) => project.id == 3,
    );
    await repository.saveProject(
      Project(
        id: support.id,
        uuid: support.uuid,
        companyId: other,
        name: support.name,
        start: support.start,
        rate: support.rate,
      ),
    );
    expect(paymentsOf(await repository.data(), other), [
      [
        500.0,
        {3: 500.0},
      ],
      [
        300.0,
        {3: 300.0},
      ],
    ]);
  });

  test('a project is archived on a day, and opened again', () async {
    final db = await openDevice();
    await seedProjects(archived: {1: '2026-11-20'})(db);
    final repository = ProjectsRepository(db);
    Future<Map<String, LocalDate?>> archived() async => {
      for (final project in (await repository.data()).projects)
        project.name: project.archived,
    };
    expect(await archived(), {
      'Website': const LocalDate(2026, 11, 20),
      'App': null,
      'Support': null,
      'Shop': null,
    });

    await repository.archiveProject(1, null);
    expect((await archived()).values, everyElement(isNull));
    await repository.archiveProject(1, const LocalDate(2026, 11, 28));
    expect((await archived())['Website'], const LocalDate(2026, 11, 28));
  });

  test('an archived project keeps its part of a payment when a project it '
      'shares it with is deleted or moved', () async {
    for (final move in [false, true]) {
      final db = await MemoryDatabases().open('device $move.db');
      addTearDown(db.close);
      await seedProjects(archived: {1: '2026-11-20'})(db);
      final repository = ProjectsRepository(db);
      if (move) {
        await repository.saveProject(
          const Project(
            id: 2,
            uuid: 'app',
            companyId: 2,
            name: 'App',
            start: LocalDate(2026, 2, 1),
            rate: 60,
          ),
        );
      } else {
        await repository.deleteProject(2);
      }
      expect(paymentsOf(await repository.data(), 1), [
        [
          3000.0,
          {1: 3000.0},
        ],
        [
          1000.0,
          {1: 1000.0},
        ],
      ], reason: 'moved: $move');
    }
  });

  test('deleting a company deletes its projects, their hours, its payments '
      'and charts', () async {
    final db = await openDevice();
    await seedProjects(
      charts: {
        const ProjectsScope.overview(): [ProjectsChartKind.perYear],
        const ProjectsScope.company(1): [ProjectsChartKind.paidPerMonth],
        const ProjectsScope.project(3): [ProjectsChartKind.hoursPerMonth],
      },
    )(db);
    final repository = ProjectsRepository(db);
    await repository.deleteCompany(1);
    final data = await repository.data();
    expect([for (final c in data.companies) c.name], ['Nordic AB']);
    expect([for (final p in data.projects) p.name], ['Shop']);
    expect(data.entries, hasLength(2));
    expect([for (final p in data.payments) p.companyId], [2]);
    expect(data.charts.keys, [const ProjectsScope.overview()]);
  });

  test('deleting everything leaves the other utilities', () async {
    final db = await openDevice();
    await seedProjects()(db);
    await seedFinances()(db);
    await ProjectsRepository(db).deleteAll();
    final data = await ProjectsRepository(db).data();
    expect(data.companies, isEmpty);
    expect(data.projects, isEmpty);
    expect(data.entries, isEmpty);
    expect(data.payments, isEmpty);
    expect(data.settings, isNull);
    expect((await FinancesRepository(db).data()).balances, isNotEmpty);
  });
}
