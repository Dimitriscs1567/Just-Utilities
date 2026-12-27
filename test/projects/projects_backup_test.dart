import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/projects/project.dart';
import 'package:just_utilities/src/models/projects/projects_backup.dart';
import 'package:just_utilities/src/models/projects/projects_chart.dart';
import 'package:just_utilities/src/models/shared/backup_file.dart';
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

void main() {
  test('an export holds the Projects stores record for record, as the '
      'database keeps them', () async {
    final db = await openDevice('laptop.db');
    await seedProjects(
      charts: {
        const ProjectsScope.company(1): [ProjectsChartKind.paidPerMonth],
      },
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
    });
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

    final data = await into.data();
    final names = {for (final p in data.projects) p.id: p.name};
    expect(
      [
        for (final part in data.payments.last.projects)
          (names[part.projectId], part.amount),
      ],
      [('Support', 140.0), ('App', 160.0)],
    );
    expect(data.payments.first.projects, isEmpty);
    expect((await plan(from, into)).isEmpty, isTrue);
  });

  test("a payment's part for a project that is another company's here has no "
      'project', () async {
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
    await from.savePayment(
      payment(1, '2026-11-28', 300, parts: {3: 140, 2: 160}),
    );

    await into.importBackup(await plan(from, into));

    final data = await into.data();
    final app = data.projects.firstWhere((p) => p.name == 'App');
    final added = data.payments.last;
    expect(added.amount, 300);
    expect(
      [for (final part in added.projects) (part.projectId, part.amount)],
      [(app.id, 160.0)],
    );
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
          ...project,
        }),
        const BackupRecord(2, {
          'uuid': 'q',
          'companyId': 2,
          'name': 'Site',
          'start': '2026-02-01',
          'rate': 60,
          'fixedPrice': null,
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
