import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/projects/project.dart';
import 'package:just_utilities/src/models/projects/projects_backup.dart';
import 'package:just_utilities/src/models/projects/projects_chart.dart';
import 'package:just_utilities/src/models/shared/backup_file.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/providers/shared/database_provider.dart';
import 'package:just_utilities/src/providers/shared/formats_providers.dart';
import 'package:just_utilities/src/providers/shared/utilities_providers.dart';
import 'package:just_utilities/src/repositories/projects/projects_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';
import 'package:just_utilities/src/services/migrations/migrations.dart';

import '../support/projects_seed.dart';

Future<AppDatabase> openDevice(String name) async {
  final db = await MemoryDatabases().open(name);
  addTearDown(db.close);
  return db;
}

/// The laptop: [seedProjects] with an overview chart and one on App's page.
Future<ProjectsRepository> laptop() async {
  final db = await openDevice('laptop.db');
  await seedProjects(
    charts: {
      const ProjectsScope.overview(): [ProjectsChartKind.earnedAndPaid],
      const ProjectsScope.project(2): [ProjectsChartKind.hoursPerMonth],
    },
  )(db);
  return ProjectsRepository(db);
}

/// [stores] through JSON, as in a file.
Map<String, List<BackupRecord>> throughJson(
  Map<String, List<BackupRecord>> stores,
) => BackupFile.fromJson(
  jsonDecode(
    jsonEncode(
      BackupFile(
        exportedAt: null,
        stores: stores,
      ).toJson(version: schemaVersion),
    ),
  ) as Map<String, Object?>,
).stores;

Future<ProjectsImport> plan(
  ProjectsRepository from,
  ProjectsRepository into,
) async => ProjectsImport.plan(
  ProjectsBackup.fromStores(
    throughJson(ProjectsBackup.storesOf(await from.data())),
  ),
  await into.data(),
);

/// Each payment's company, amount and parts, by project.
List<List<Object>> paymentsIn(ProjectsData data) {
  final companies = {for (final c in data.companies) c.id: c.name};
  final projects = {for (final p in data.projects) p.id: p.name};
  return [
    for (final payment in data.payments)
      [
        companies[payment.companyId]!,
        payment.amount,
        {
          for (final part in payment.projects)
            projects[part.projectId]!: part.amount,
        },
      ],
  ];
}

void main() {
  test('an export holds the Projects stores record for record, as the '
      'database keeps them', () async {
    final db = await openDevice('laptop.db');
    await seedProjects(
      charts: {
        const ProjectsScope.company(1): [ProjectsChartKind.paidPerMonth],
      },
      archived: {1: '2026-11-20'},
    )(db);
    await ProjectsRepository(db)
        .savePayment(payment(1, '2026-11-28', 300, parts: {3: 140, 2: 160}));
    final stores = ProjectsBackup.storesOf(await ProjectsRepository(db).data());
    for (final name in [
      'companies',
      'projects',
      'hours',
      'payments',
      'projectsCharts',
      'projectsSettings',
    ]) {
      expect(
        {for (final record in stores[name]!) record.key: record.value},
        {
          for (final record in await db.find(Collection<Object>(name)))
            record.key: record.value,
        },
        reason: name,
      );
    }
    expect(stores['projects']![1].value, {
      'uuid': isA<String>(),
      'companyId': 1,
      'name': 'App',
      'start': '2026-02-01',
      'rate': 60.0,
      'fixedPrice': null,
      'archived': null,
    });
    expect(stores['projects']!.first.value['archived'], '2026-11-20');
    expect(stores['payments']!.last.value, {
      'uuid': isA<String>(),
      'companyId': 1,
      'date': '2026-11-28',
      'amount': 300.0,
      'projects': [
        {'projectId': 3, 'amount': 140.0},
        {'projectId': 2, 'amount': 160.0},
      ],
    });
  });

  test("a payment's projects are the ones of their uuids here", () async {
    final from = await laptop();
    await from.savePayment(
      payment(1, '2026-11-28', 300, parts: {3: 140, 2: 160}),
    );
    final into = ProjectsRepository(await openDevice('phone.db'));
    // The phone has a company with a project, so the laptop's get other ids.
    final other = await into.saveCompany(company('Other'));
    await into.saveProject(hourly(other.id!, 'Theirs', '2026-01-01', 10));

    await into.importBackup(await plan(from, into));

    expect(paymentsIn(await into.data()), [
      [
        'Acme',
        3000.0,
        {'Website': 3000.0},
      ],
      [
        'Acme',
        1500.0,
        {'Website': 1000.0, 'App': 500.0},
      ],
      [
        'Nordic AB',
        1000.0,
        {'Shop': 1000.0},
      ],
      [
        'Acme',
        300.0,
        {'Support': 140.0, 'App': 160.0},
      ],
    ]);
    expect((await plan(from, into)).isEmpty, isTrue);
  });

  test("a payment's part for a project that is another company's here goes to "
      'that company', () async {
    final from = await laptop();
    final into = ProjectsRepository(await openDevice('phone.db'));
    await into.importBackup(await plan(from, into));
    // Here Support has moved to Nordic AB; then Acme pays for it there.
    final here = await into.data();
    final support = here.projects.firstWhere((p) => p.name == 'Support');
    await into.saveProject(
      Project(
        id: support.id,
        uuid: support.uuid,
        companyId: here.companies.last.id!,
        name: support.name,
        start: support.start,
        rate: support.rate,
      ),
    );
    final shared = await from.savePayment(
      payment(1, '2026-11-27', 300, parts: {3: 90, 2: 210}),
    );
    final own = await from.savePayment(
      payment(1, '2026-11-28', 50, parts: {3: 50}),
    );

    await into.importBackup(await plan(from, into));

    final data = await into.data();
    final added = paymentsIn(data).skip(3);
    expect(added, [
      [
        'Acme',
        210.0,
        {'App': 210.0},
      ],
      [
        'Nordic AB',
        90.0,
        {'Support': 90.0},
      ],
      [
        'Nordic AB',
        50.0,
        {'Support': 50.0},
      ],
    ]);
    // They're here now, so another import adds nothing.
    expect({
      for (final payment in data.payments) payment.uuid,
    }, containsAll([shared.uuid, own.uuid]));
    expect((await plan(from, into)).isEmpty, isTrue);
  });

  test('an archived project arrives archived, with its hours and its '
      'payments; one that is here already stays open', () async {
    final db = await openDevice('laptop.db');
    await seedProjects(archived: {1: '2026-11-20'})(db);
    final from = ProjectsRepository(db);
    final into = ProjectsRepository(await openDevice('phone.db'));
    await into.importBackup(await plan(from, into));
    final data = await into.data();
    expect(
      {for (final project in data.projects) project.name: project.archived},
      {
        'Website': const LocalDate(2026, 11, 20),
        'App': null,
        'Support': null,
        'Shop': null,
      },
    );
    expect(paymentsIn(data), hasLength(3));

    await from.archiveProject(4, const LocalDate(2026, 11, 28));
    await into.importBackup(await plan(from, into));
    expect((await into.data()).projects.last.archived, isNull);
  });

  test('hours and payments of a project archived here are left out, and it '
      'says so', () async {
    final from = await laptop();
    final db = await openDevice('phone.db');
    final into = ProjectsRepository(db);
    await into.importBackup(await plan(from, into));
    final website = (await into.data()).projects.first;
    // The laptop goes on with Website, and with App.
    await from.saveHours(hours(1, '2026-11-26', 2, 'Fixes'));
    await from.saveHours(hours(1, '2026-11-27', 1, 'More fixes'));
    await from.saveHours(hours(2, '2026-11-27', 3, 'Release'));
    await from.savePayment(
      payment(1, '2026-11-27', 300, parts: {2: 200, 1: 100}),
    );
    await from.savePayment(payment(1, '2026-11-28', 50, parts: {2: 50}));
    final early = await plan(from, into);
    expect(early.archivedLeftOut, isEmpty);
    await into.archiveProject(website.id!, const LocalDate(2026, 11, 28));

    final next = await plan(from, into);
    expect([for (final entry in next.newEntries) entry.task], ['Release']);
    expect([for (final p in next.newPayments) p.amount], [50]);
    expect(next.archivedLeftOut, {website.uuid: (entries: 2, payments: 1)});
    expect((next.entriesHere, next.paymentsHere), (8, 3));

    // The dialog names it.
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        numberLocaleProvider.overrideWithValue('en_US'),
      ],
    );
    addTearDown(container.dispose);
    final section = container
        .read(backupSectionsProvider)
        .firstWhere((section) => section.key == 'projects');
    final import = await section.plan(
      throughJson(ProjectsBackup.storesOf(await from.data())),
    );
    expect(import.leftOut, [
      "2 lines of hours and 1 payment for Website, as it's archived on this "
          'device.',
    ]);

    // Archived after the dialog was made: the import leaves them out too.
    final added = await into.importBackup(early);
    expect((added.entries, added.payments), (1, 1));
    expect((await into.data()).payments, hasLength(4));
  });

  test('a payment that waited for a project goes to one here', () async {
    final from = ProjectsRepository(await openDevice('laptop.db'));
    final solo = await from.saveCompany(company('Solo'));
    await from.savePayment(payment(solo.id!, '2026-09-01', 500));
    final into = ProjectsRepository(await openDevice('phone.db'));
    await into.importBackup(await plan(from, into));
    expect((await into.data()).payments.single.waiting, 500);

    final here = (await into.data()).companies.single.id!;
    await into.saveProject(hourly(here, 'Shop', '2026-09-01', 50));
    await from.savePayment(payment(solo.id!, '2026-10-01', 300));
    await into.importBackup(await plan(from, into));
    expect(paymentsIn(await into.data()), [
      [
        'Solo',
        500.0,
        {'Shop': 500.0},
      ],
      [
        'Solo',
        300.0,
        {'Shop': 300.0},
      ],
    ]);
  });

  test(
    'an empty device gets everything, under its own ids, and only once',
    () async {
      final from = await laptop();
      final into = ProjectsRepository(await openDevice('phone.db'));
      // The phone has a company of its own, so the laptop's get other ids.
      await into.saveCompany(company('Other'));

      final first = await plan(from, into);
      expect(
        [for (final c in first.newCompanies) c.name],
        ['Acme', 'Nordic AB'],
      );
      expect(first.newProjects, hasLength(4));
      expect(first.newEntries, hasLength(8));
      expect(first.newPayments, hasLength(3));
      expect(first.newCharts, hasLength(2));
      final added = await into.importBackup(first);
      expect(added, (
        companies: 2,
        projects: 4,
        entries: 8,
        payments: 3,
        charts: 2,
      ));

      final data = await into.data();
      expect(
        [for (final c in data.companies) (c.id, c.name)],
        [(1, 'Other'), (2, 'Acme'), (3, 'Nordic AB')],
      );
      final app = data.projects.firstWhere((p) => p.name == 'App');
      expect(app.companyId, 2);
      expect(data.entries.where((e) => e.projectId == app.id), hasLength(4));
      expect(
        data.charts[ProjectsScope.project(app.id!)]!.single.kind,
        ProjectsChartKind.hoursPerMonth,
      );
      expect(
        [for (final p in data.payments) (p.companyId, p.amount)],
        [(2, 3000.0), (2, 1500.0), (3, 1000.0)],
      );

      final second = await plan(from, into);
      expect(second.isEmpty, isTrue);
      expect(second.companiesHere, 2);
      expect(second.entriesHere, 8);
      expect(await into.importBackup(first), (
        companies: 0,
        projects: 0,
        entries: 0,
        payments: 0,
        charts: 0,
      ));
    },
  );

  test('a chart whose screen shows its kind is left out; new hours join '
      'their project here', () async {
    final from = await laptop();
    final into = ProjectsRepository(await openDevice('phone.db'));
    await into.importBackup(await plan(from, into));
    // The laptop logs more hours and adds a chart the phone's overview has.
    await from.saveHours(hours(2, '2026-11-27', 3, 'Release'));
    await into.saveCharts(const ProjectsScope.overview(), [
      ...(await into.data()).charts[const ProjectsScope.overview()]!,
      newProjectsChart(ProjectsChartKind.perYear),
    ]);
    await from.saveCharts(const ProjectsScope.overview(), [
      ...(await from.data()).charts[const ProjectsScope.overview()]!,
      newProjectsChart(ProjectsChartKind.perYear),
    ]);

    final next = await plan(from, into);
    expect(next.newCompanies, isEmpty);
    expect(next.newEntries.single.task, 'Release');
    expect(next.newCharts, isEmpty);
    expect(next.chartsLeftOut.single.chart.kind, ProjectsChartKind.perYear);
    await into.importBackup(next);
    final app = (await into.data()).projects.firstWhere((p) => p.name == 'App');
    expect(
      (await into.data()).entries.where((e) => e.projectId == app.id),
      hasLength(5),
    );
  });

  test('anything the database would not keep makes the stores damaged', () {
    Map<String, Object?> part(Object? projectId, Object? amount) => {
      'projectId': projectId,
      'amount': amount,
    };
    Map<String, List<BackupRecord>> stores({
      Map<String, Object?> project = const {},
      Map<String, Object?> hoursEntry = const {},
      Map<String, Object?> payment = const {},
      String chartKey = 'overview',
      String chartKind = 'earnedAndPaid',
    }) => {
      'companies': [
        const BackupRecord(1, {'uuid': 'c', 'name': 'Acme', 'currency': 'EUR'}),
        const BackupRecord(2, {'uuid': 'd', 'name': 'Two', 'currency': 'EUR'}),
      ],
      'projects': [
        BackupRecord(1, {
          'uuid': 'p',
          'companyId': 1,
          'name': 'App',
          'start': '2026-02-01',
          'rate': 60,
          'fixedPrice': null,
          'archived': null,
          ...project,
        }),
        const BackupRecord(2, {
          'uuid': 'q',
          'companyId': 2,
          'name': 'Site',
          'start': '2026-02-01',
          'rate': 60,
          'fixedPrice': null,
          'archived': '2026-11-20',
        }),
      ],
      'hours': [
        BackupRecord(1, {
          'uuid': 'h',
          'projectId': 1,
          'date': '2026-02-03',
          'hours': 2,
          'task': 'Work',
          ...hoursEntry,
        }),
      ],
      'payments': [
        BackupRecord(1, {
          'uuid': 'm',
          'companyId': 1,
          'date': '2026-03-01',
          'amount': 100,
          'projects': [part(1, 60)],
          ...payment,
        }),
      ],
      'projectsCharts': [
        BackupRecord(chartKey, {
          'charts': [
            {'uuid': 'x', 'kind': chartKind, 'period': 'all'},
          ],
        }),
      ],
    };
    final fine = ProjectsBackup.fromStores(stores());
    expect(fine.projects.first.companyUuid, 'c');
    expect(
      [for (final project in fine.projects) project.archived],
      [null, const LocalDate(2026, 11, 20)],
    );
    expect(fine.entries.single.projectUuid, 'p');
    expect(fine.payments.single.projects, [('p', 60.0)]);
    expect(
      ProjectsBackup.fromStores(stores(chartKey: 'project:1'))
          .charts
          .single
          .place,
      const BackupChartPlace.project('p'),
    );

    for (final bad in [
      stores(project: {'companyId': 9}),
      stores(project: {'fixedPrice': 5000}),
      stores(project: {'rate': null}),
      stores(project: {'rate': 0}),
      stores(project: {'start': '2026-02-30'}),
      stores(project: {'archived': 'yesterday'}),
      stores(project: {'archived': true}),
      stores(hoursEntry: {'projectId': 9}),
      stores(hoursEntry: {'hours': 0}),
      // A payment for no project there, another company's, the same one
      // twice, nothing, or more than all of it; or without the list.
      stores(
        payment: {
          'projects': [part(9, 60)],
        },
      ),
      stores(
        payment: {
          'projects': [part(2, 60)],
        },
      ),
      stores(
        payment: {
          'projects': [part(1, 60), part(1, 40)],
        },
      ),
      stores(
        payment: {
          'projects': [part(1, 0)],
        },
      ),
      stores(
        payment: {
          'projects': [part(1, 100.01)],
        },
      ),
      stores(payment: {'projects': 60}),
      stores(payment: {'projects': null}),
      stores(chartKey: 'project:9'),
      stores(chartKey: 'project:1', chartKind: 'paidPerMonth'),
      stores(chartKind: 'unknown'),
    ]) {
      expect(
        () => ProjectsBackup.fromStores(bad),
        throwsA(isA<BackupException>()),
      );
    }
  });
}
