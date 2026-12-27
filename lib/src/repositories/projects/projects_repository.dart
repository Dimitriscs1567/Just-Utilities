import '../../models/projects/company.dart';
import '../../models/projects/hours_entry.dart';
import '../../models/projects/payment.dart';
import '../../models/projects/project.dart';
import '../../models/projects/projects_backup.dart';
import '../../models/projects/projects_chart.dart';
import '../../models/projects/projects_math.dart';
import '../../models/projects/projects_settings.dart';
import '../../models/shared/local_date.dart';
import '../../services/database/app_database.dart';

/// The user's Projects data: companies, their projects, the hours logged on
/// them, the companies' payments, each screen's charts and the currency
/// picked to show amounts in. Every record is read and written through its
/// model's `fromJson` / `toJson`.
class ProjectsRepository {
  ProjectsRepository(this._db);

  final AppDatabase _db;

  static const _companies = Collection<int>(ProjectsBackup.companiesStore);
  static const _projects = Collection<int>(ProjectsBackup.projectsStore);
  static const _hours = Collection<int>(ProjectsBackup.hoursStore);
  static const _payments = Collection<int>(ProjectsBackup.paymentsStore);
  static const _charts = Collection<String>(ProjectsBackup.chartsStore);
  static const _settings = Collection<String>(ProjectsBackup.settingsStore);
  static const _settingsKey = ProjectsBackup.settingsKey;

  static const _byKey = DataQuery(sortBy: [DataQuery.key]);

  /// `yyyy-MM-dd` sorts in time order.
  static const _byDate = DataQuery(sortBy: ['date', DataQuery.key]);

  /// Every company, in the order they were added.
  Stream<List<Company>> watchCompanies() => _db
      .watch(_companies, _byKey)
      .map(
        (records) => [
          for (final r in records) Company.fromJson(r.key, r.value),
        ],
      );

  /// Saves a new company (returned with its id) or an edited one.
  Future<Company> saveCompany(Company company) async {
    final id = company.id;
    if (id != null) {
      await _db.put(_companies, id, company.toJson());
      return company;
    }
    return company.copyWith(id: await _db.add(_companies, company.toJson()));
  }

  /// Deletes the company with its projects, their hours, its payments and
  /// the charts of its and its projects' screens. The database can give a
  /// deleted id to the next new record, so nothing may be left under it.
  Future<void> deleteCompany(int id) => _db.transaction((session) async {
    await session.deleteWhere(_payments, DataQuery(where: ('companyId', id)));
    final projects = await session.find(
      _projects,
      DataQuery(where: ('companyId', id)),
    );
    for (final project in projects) {
      await _deleteProject(session, project.key);
    }
    await session.delete(_charts, ProjectsScope.company(id).key);
    await session.delete(_companies, id);
  });

  /// Every project, in the order they were added.
  Stream<List<Project>> watchProjects() => _db
      .watch(_projects, _byKey)
      .map(
        (records) => [
          for (final r in records) Project.fromJson(r.key, r.value),
        ],
      );

  /// Saves a new project (returned with its id) or an edited one. One that
  /// moved to another company takes what was paid for it along: payments
  /// that are all for it move too, and one it shares with other projects is
  /// split in two. Its company's payments that wait for a project go to it.
  Future<Project> saveProject(Project project) =>
      _db.transaction((session) async {
        final id = project.id;
        if (id == null) {
          final added = project.copyWith(
            id: await session.add(_projects, project.toJson()),
          );
          await _connectWaiting(session, project.companyId);
          return added;
        }
        final record = await session.get(_projects, id);
        await session.put(_projects, id, project.toJson());
        if (record != null &&
            Project.fromJson(id, record).companyId != project.companyId) {
          for (final payment in await _paymentsOf(session, id)) {
            final (:stays, :goes) = payment.movedWith(
              id,
              companyId: project.companyId,
            );
            if (stays != null) {
              await session.put(_payments, payment.id!, stays.toJson());
              await session.add(_payments, goes.toJson());
            } else {
              await session.put(_payments, payment.id!, goes.toJson());
            }
          }
          await _connectWaiting(session, project.companyId);
        }
        return project;
      });

  /// Archives the project on [date], or opens it again (null).
  Future<void> archiveProject(int id, LocalDate? date) =>
      _db.transaction((session) async {
        final record = await session.get(_projects, id);
        if (record == null) return;
        final project = Project.fromJson(id, record).archivedOn(date);
        await session.put(_projects, id, project.toJson());
        await _connectWaiting(session, project.companyId);
      });

  /// Deletes the project with its hours, its page's charts and what was
  /// paid for it: payments that are all for it, and its part of the ones it
  /// shares with other projects.
  Future<void> deleteProject(int id) =>
      _db.transaction((session) => _deleteProject(session, id));

  static Future<void> _deleteProject(DatabaseSession session, int id) async {
    await session.deleteWhere(_hours, DataQuery(where: ('projectId', id)));
    for (final payment in await _paymentsOf(session, id)) {
      if (payment.without(id) case final rest?) {
        await session.put(_payments, payment.id!, rest.toJson());
      } else {
        await session.delete(_payments, payment.id!);
      }
    }
    await session.delete(_charts, ProjectsScope.project(id).key);
    await session.delete(_projects, id);
  }

  /// The payments that belong to the project [id].
  static Future<List<Payment>> _paymentsOf(
    DatabaseSession session,
    int id,
  ) async => [
    for (final record in await session.find(_payments))
      if (Payment.fromJson(record.key, record.value) case final payment
          when payment.partOf(id) > 0)
        payment,
  ];

  /// Connects the money of the company's payments that waits for a project
  /// (it had none) to its open projects, if it has any now.
  static Future<void> _connectWaiting(
    DatabaseSession session,
    int companyId,
  ) async {
    final ofCompany = DataQuery(where: ('companyId', companyId));
    final payments = [
      for (final r in await session.find(_payments, ofCompany))
        Payment.fromJson(r.key, r.value),
    ];
    if (payments.every((payment) => payment.waiting == 0)) return;
    final company = await session.get(_companies, companyId);
    if (company == null) return;
    final work = companiesWork(
      companies: [Company.fromJson(companyId, company)],
      projects: [
        for (final r in await session.find(_projects, ofCompany))
          Project.fromJson(r.key, r.value),
      ],
      entries: [
        for (final r in await session.find(_hours))
          HoursEntry.fromJson(r.key, r.value),
      ],
      payments: payments,
    ).single;
    for (final payment in connectWaiting(work)) {
      await session.put(_payments, payment.id!, payment.toJson());
    }
  }

  /// Every line of hours, by date.
  Stream<List<HoursEntry>> watchHours() => _db
      .watch(_hours, _byDate)
      .map(
        (records) => [
          for (final r in records) HoursEntry.fromJson(r.key, r.value),
        ],
      );

  /// Saves a new line of hours (returned with its id) or an edited one.
  Future<HoursEntry> saveHours(HoursEntry entry) async {
    final id = entry.id;
    if (id != null) {
      await _db.put(_hours, id, entry.toJson());
      return entry;
    }
    return entry.copyWith(id: await _db.add(_hours, entry.toJson()));
  }

  Future<void> deleteHours(int id) => _db.delete(_hours, id);

  /// Every payment, by date.
  Stream<List<Payment>> watchPayments() => _db
      .watch(_payments, _byDate)
      .map(
        (records) => [
          for (final r in records) Payment.fromJson(r.key, r.value),
        ],
      );

  /// Saves a new payment (returned with its id) or an edited one.
  Future<Payment> savePayment(Payment payment) async {
    final id = payment.id;
    if (id != null) {
      await _db.put(_payments, id, payment.toJson());
      return payment;
    }
    return payment.copyWith(id: await _db.add(_payments, payment.toJson()));
  }

  Future<void> deletePayment(int id) => _db.delete(_payments, id);

  /// The charts on [scope]'s screen, in order; none until the user adds
  /// some.
  Stream<List<ProjectsChart>> watchCharts(ProjectsScope scope) => _db
      .watchRecord(_charts, scope.key)
      .map(
        (json) => json == null ? const [] : ProjectsChart.listFromJson(json),
      );

  /// Every screen's charts.
  Stream<Map<ProjectsScope, List<ProjectsChart>>> watchAllCharts() =>
      _db.watch(_charts).map(_chartsByScope);

  Future<void> saveCharts(ProjectsScope scope, List<ProjectsChart> charts) =>
      _db.put(_charts, scope.key, ProjectsChart.listToJson(charts));

  static Map<ProjectsScope, List<ProjectsChart>> _chartsByScope(
    List<DataRecord<String>> records,
  ) => {
    for (final r in records)
      ?ProjectsScope.fromKey(r.key): ProjectsChart.listFromJson(r.value),
  };

  /// The currency the user picked on the chip; null until they pick one.
  Stream<ProjectsSettings?> watchSettings() => _db
      .watchRecord(_settings, _settingsKey)
      .map((json) => json == null ? null : ProjectsSettings.fromJson(json));

  Future<void> saveSettings(ProjectsSettings settings) =>
      _db.put(_settings, _settingsKey, settings.toJson());

  /// Everything at one moment: what a backup holds.
  Future<ProjectsData> data() => _db.transaction((session) async {
    final (companies, projects, entries, payments, charts, settings) = await (
      session.find(_companies, _byKey),
      session.find(_projects, _byKey),
      session.find(_hours, _byDate),
      session.find(_payments, _byDate),
      session.find(_charts),
      session.get(_settings, _settingsKey),
    ).wait;
    return ProjectsData(
      companies: [for (final r in companies) Company.fromJson(r.key, r.value)],
      projects: [for (final r in projects) Project.fromJson(r.key, r.value)],
      entries: [for (final r in entries) HoursEntry.fromJson(r.key, r.value)],
      payments: [for (final r in payments) Payment.fromJson(r.key, r.value)],
      charts: _chartsByScope(charts),
      settings: settings == null ? null : ProjectsSettings.fromJson(settings),
    );
  });

  /// Adds what [plan] adds, in one transaction, and says what it added.
  /// Anything that has appeared here since the plan was made is skipped (a
  /// uuid, a kind of chart on its screen), so importing twice adds nothing
  /// the second time; so are hours and payments of a project archived here.
  /// A project, line of hours or payment is added under the company or
  /// project of its uuid, here already or added with it; a payment's part
  /// for a project that moved to another company here goes to that company.
  Future<ImportedProjects> importBackup(ProjectsImport plan) => _db.transaction(
    (session) async {
      final companyIds = <String, int>{
        for (final r in await session.find(_companies))
          Company.fromJson(r.key, r.value).uuid: r.key,
      };
      var companies = 0;
      for (final company in plan.newCompanies) {
        if (companyIds.containsKey(company.uuid)) continue;
        companyIds[company.uuid] = await session.add(
          _companies,
          company.toJson(),
        );
        companies++;
      }

      final projectsHere = <String, Project>{};
      for (final r in await session.find(_projects)) {
        final project = Project.fromJson(r.key, r.value);
        projectsHere[project.uuid] = project;
      }
      final archivedHere = {
        for (final project in projectsHere.values)
          if (project.isArchived) project.uuid,
      };
      var projects = 0;
      for (final item in plan.newProjects) {
        final companyId = companyIds[item.companyUuid];
        if (companyId == null || projectsHere.containsKey(item.uuid)) continue;
        final project = item.toProject(companyId);
        projectsHere[item.uuid] = project.copyWith(
          id: await session.add(_projects, project.toJson()),
        );
        projects++;
      }

      final entryIds = {
        for (final r in await session.find(_hours))
          HoursEntry.fromJson(r.key, r.value).uuid,
      };
      var entries = 0;
      for (final entry in plan.newEntries) {
        final projectId = projectsHere[entry.projectUuid]?.id;
        if (projectId == null ||
            archivedHere.contains(entry.projectUuid) ||
            !entryIds.add(entry.uuid)) {
          continue;
        }
        await session.add(_hours, entry.toEntry(projectId).toJson());
        entries++;
      }

      final paymentIds = {
        for (final r in await session.find(_payments))
          Payment.fromJson(r.key, r.value).uuid,
      };
      var payments = 0;
      for (final payment in plan.newPayments) {
        final companyId = companyIds[payment.companyUuid];
        if (companyId == null ||
            payment.projects.any((part) => archivedHere.contains(part.$1)) ||
            !paymentIds.add(payment.uuid)) {
          continue;
        }
        for (final item in payment.toPayments(companyId, projectsHere)) {
          await session.add(_payments, item.toJson());
        }
        payments++;
      }
      for (final companyId in companyIds.values) {
        await _connectWaiting(session, companyId);
      }

      final lists = _chartsByScope(await session.find(_charts));
      final chartIds = {
        for (final list in lists.values)
          for (final chart in list) chart.uuid,
      };
      final changed = <ProjectsScope>{};
      var charts = 0;
      for (final item in plan.newCharts) {
        final place = item.place;
        final scope = switch ((place.companyUuid, place.projectUuid)) {
          (final uuid?, _) => switch (companyIds[uuid]) {
            final id? => ProjectsScope.company(id),
            null => null,
          },
          (_, final uuid?) => switch (projectsHere[uuid]?.id) {
            final id? => ProjectsScope.project(id),
            null => null,
          },
          _ => const ProjectsScope.overview(),
        };
        if (scope == null) continue;
        final list = lists.putIfAbsent(scope, () => []);
        if (list.any((here) => here.kind == item.chart.kind) ||
            !chartIds.add(item.chart.uuid)) {
          continue;
        }
        list.add(item.chart);
        changed.add(scope);
        charts++;
      }
      for (final scope in changed) {
        await session.put(
          _charts,
          scope.key,
          ProjectsChart.listToJson(lists[scope]!),
        );
      }

      final settings = plan.settings;
      if (settings != null &&
          await session.get(_settings, _settingsKey) == null) {
        await session.put(_settings, _settingsKey, settings.toJson());
      }
      return (
        companies: companies,
        projects: projects,
        entries: entries,
        payments: payments,
        charts: charts,
      );
    },
  );

  /// Deletes everything Projects keeps: companies, projects, hours,
  /// payments, charts and the currency picked.
  Future<void> deleteAll() => _db.transaction((session) async {
    await session.deleteWhere(_companies);
    await session.deleteWhere(_projects);
    await session.deleteWhere(_hours);
    await session.deleteWhere(_payments);
    await session.deleteWhere(_charts);
    await session.deleteWhere(_settings);
  });
}
