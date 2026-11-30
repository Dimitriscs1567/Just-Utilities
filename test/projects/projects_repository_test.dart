import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/projects/projects_chart.dart';
import 'package:just_utilities/src/models/projects/projects_settings.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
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
    expect(data.payments, hasLength(3));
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
