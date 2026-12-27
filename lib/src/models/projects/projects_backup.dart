import '../../utils/cents.dart';
import '../../utils/ids.dart';
import '../shared/backup_file.dart';
import '../shared/backup_json.dart';
import '../shared/chart_period.dart';
import '../shared/finance_currency.dart';
import '../shared/local_date.dart';
import 'company.dart';
import 'hours_entry.dart';
import 'payment.dart';
import 'project.dart';
import 'projects_chart.dart';
import 'projects_settings.dart';

/// Everything Projects keeps for the user at one moment: what a backup
/// holds.
class ProjectsData {
  const ProjectsData({
    required this.companies,
    required this.projects,
    required this.entries,
    required this.payments,
    required this.charts,
    required this.settings,
  });

  /// In the order they were added.
  final List<Company> companies;

  /// In the order they were added.
  final List<Project> projects;

  /// By date.
  final List<HoursEntry> entries;

  /// By date.
  final List<Payment> payments;

  /// Each screen's charts, in order.
  final Map<ProjectsScope, List<ProjectsChart>> charts;

  /// Null until the user picks a currency on the chip.
  final ProjectsSettings? settings;
}

/// A project in a backup, whose company is named by its uuid.
class BackupProject {
  const BackupProject({
    required this.uuid,
    required this.companyUuid,
    required this.name,
    required this.start,
    required this.rate,
    required this.fixedPrice,
    required this.archived,
  });

  final String uuid;
  final String companyUuid;
  final String name;
  final LocalDate start;
  final double? rate;
  final double? fixedPrice;

  /// The day it was archived; null when it's open.
  final LocalDate? archived;

  /// The project on this device, where its company is [companyId].
  Project toProject(int companyId) => Project(
    uuid: uuid,
    companyId: companyId,
    name: name,
    start: start,
    rate: rate,
    fixedPrice: fixedPrice,
    archived: archived,
  );
}

/// Hours in a backup, whose project is named by its uuid.
class BackupHours {
  const BackupHours({
    required this.uuid,
    required this.projectUuid,
    required this.date,
    required this.hours,
    required this.task,
  });

  final String uuid;
  final String projectUuid;
  final LocalDate date;
  final double hours;
  final String task;

  /// The entry on this device, where its project is [projectId].
  HoursEntry toEntry(int projectId) => HoursEntry(
    uuid: uuid,
    projectId: projectId,
    date: date,
    hours: hours,
    task: task,
  );
}

/// A payment in a backup, whose company and projects are named by their
/// uuids.
class BackupPayment {
  const BackupPayment({
    required this.uuid,
    required this.companyUuid,
    required this.date,
    required this.amount,
    required this.projects,
  });

  final String uuid;
  final String companyUuid;
  final LocalDate date;
  final double amount;

  /// The projects it belongs to (by uuid), in order, with what each gets of
  /// it.
  final List<(String projectUuid, double amount)> projects;

  /// The payment on this device, where its company is [companyId] and
  /// [projectsHere] are the projects by uuid: itself, and one more for each
  /// other company that some of its projects moved to here, with their
  /// parts of it. The first has its uuid.
  List<Payment> toPayments(int companyId, Map<String, Project> projectsHere) {
    final byCompany = <int, List<PaymentProject>>{};
    for (final (projectUuid, amount) in projects) {
      final project = projectsHere[projectUuid];
      if (project == null) continue;
      byCompany
          .putIfAbsent(project.companyId, () => [])
          .add(PaymentProject(projectId: project.id!, amount: amount));
    }
    final own = byCompany.remove(companyId) ?? const [];
    final elsewhere = {
      for (final MapEntry(key: company, value: parts) in byCompany.entries)
        company: toCents(parts.fold(0, (sum, part) => sum + part.amount)),
    };
    final ownAmount = toCents(
      amount - elsewhere.values.fold(0.0, (sum, amount) => sum + amount),
    );
    final payments = <Payment>[];
    void add(int companyId, double amount, List<PaymentProject> projects) =>
        payments.add(
          Payment(
            uuid: payments.isEmpty ? uuid : newUuid(),
            companyId: companyId,
            date: date,
            amount: amount,
            projects: projects,
          ),
        );
    if (ownAmount > 0) {
      add(companyId, elsewhere.isEmpty ? amount : ownAmount, own);
    }
    for (final MapEntry(key: company, value: amount) in elsewhere.entries) {
      add(company, amount, byCompany[company]!);
    }
    return payments;
  }
}

/// Whose screen a chart in a backup is on: the overview (both null), a
/// company's ([companyUuid]) or a project's ([projectUuid]).
class BackupChartPlace {
  const BackupChartPlace.overview() : companyUuid = null, projectUuid = null;

  const BackupChartPlace.company(String this.companyUuid) : projectUuid = null;

  const BackupChartPlace.project(String this.projectUuid) : companyUuid = null;

  final String? companyUuid;
  final String? projectUuid;

  @override
  bool operator ==(Object other) =>
      other is BackupChartPlace &&
      other.companyUuid == companyUuid &&
      other.projectUuid == projectUuid;

  @override
  int get hashCode => Object.hash(companyUuid, projectUuid);
}

/// A chart in a backup, on [place]'s screen.
class BackupProjectsChart {
  const BackupProjectsChart({required this.place, required this.chart});

  final BackupChartPlace place;
  final ProjectsChart chart;
}

/// What a backup's Projects stores hold, with each project, line of hours,
/// payment and chart naming its company or project by uuid (the same on
/// every device) instead of by the id it has on the device the backup came
/// from.
class ProjectsBackup {
  const ProjectsBackup({
    required this.companies,
    required this.projects,
    required this.entries,
    required this.payments,
    required this.charts,
    required this.settings,
  });

  /// Reads the Projects stores of a backup ([stores], in the current
  /// version): the database's records, whose company and project ids are
  /// the ids of the file's own companies and projects. Throws
  /// [BackupException] when they aren't what the database keeps. A uuid
  /// that comes twice is taken once.
  factory ProjectsBackup.fromStores(Map<String, List<BackupRecord>> stores) {
    final companyUuids = <int, String>{};
    final companies = <String, Company>{};
    for (final record in stores[companiesStore] ?? const <BackupRecord>[]) {
      final value = record.value;
      final company = Company(
        uuid: readString(value, 'uuid'),
        name: readString(value, 'name'),
        currency: FinanceCurrency.fromCode(value['currency']) ?? damaged(),
      );
      companyUuids[intKeyOf(record)] = company.uuid;
      companies.putIfAbsent(company.uuid, () => company);
    }
    String companyOf(Object? id) => switch (id) {
      final int id => companyUuids[id] ?? damaged(),
      _ => damaged(),
    };

    final projectUuids = <int, String>{};
    final projects = <String, BackupProject>{};
    for (final record in stores[projectsStore] ?? const <BackupRecord>[]) {
      final value = record.value;
      final rate = _optionalPositive(value, 'rate');
      final fixedPrice = _optionalPositive(value, 'fixedPrice');
      if ((rate == null) == (fixedPrice == null)) damaged();
      final project = BackupProject(
        uuid: readString(value, 'uuid'),
        companyUuid: companyOf(value['companyId']),
        name: readString(value, 'name'),
        start: readDate(value, 'start'),
        rate: rate,
        fixedPrice: fixedPrice,
        archived: value['archived'] == null
            ? null
            : readDate(value, 'archived'),
      );
      projectUuids[intKeyOf(record)] = project.uuid;
      projects.putIfAbsent(project.uuid, () => project);
    }
    String projectOf(Object? id) => switch (id) {
      final int id => projectUuids[id] ?? damaged(),
      _ => damaged(),
    };

    final entries = <String, BackupHours>{};
    for (final record in stores[hoursStore] ?? const <BackupRecord>[]) {
      intKeyOf(record);
      final value = record.value;
      final entry = BackupHours(
        uuid: readString(value, 'uuid'),
        projectUuid: projectOf(value['projectId']),
        date: readDate(value, 'date'),
        hours: readPositive(value, 'hours'),
        task: readText(value, 'task'),
      );
      entries.putIfAbsent(entry.uuid, () => entry);
    }

    final payments = <String, BackupPayment>{};
    for (final record in stores[paymentsStore] ?? const <BackupRecord>[]) {
      intKeyOf(record);
      final value = record.value;
      final companyUuid = companyOf(value['companyId']);
      final amount = readPositive(value, 'amount');
      // It belongs to projects of its company, each once, which get no more
      // than all of it (to the cent).
      final list = value['projects'];
      if (list is! List<Object?>) damaged();
      final parts = <String, double>{};
      for (final element in list) {
        final part = readMap(element);
        final projectUuid = projectOf(part['projectId']);
        if (projects[projectUuid]!.companyUuid != companyUuid ||
            parts.containsKey(projectUuid)) {
          damaged();
        }
        parts[projectUuid] = readPositive(part, 'amount');
      }
      final assigned = parts.values.fold(0.0, (sum, part) => sum + part);
      if (assigned - amount >= 0.01) damaged();
      final payment = BackupPayment(
        uuid: readString(value, 'uuid'),
        companyUuid: companyUuid,
        date: readDate(value, 'date'),
        amount: amount,
        projects: [
          for (final MapEntry(key: uuid, value: amount) in parts.entries)
            (uuid, amount),
        ],
      );
      payments.putIfAbsent(payment.uuid, () => payment);
    }

    // A screen's record is keyed `overview`, `company:<id>` or
    // `project:<id>` (the file's ids), and holds only kinds that screen
    // can show.
    final screens = <ProjectsScope, Map<String, Object?>>{};
    for (final record in stores[chartsStore] ?? const <BackupRecord>[]) {
      final scope = switch (record.key) {
        final String key => ProjectsScope.fromKey(key),
        _ => null,
      };
      if (scope == null ||
          (scope.companyId != null &&
              !companyUuids.containsKey(scope.companyId)) ||
          (scope.projectId != null &&
              !projectUuids.containsKey(scope.projectId))) {
        damaged();
      }
      screens[scope] = record.value;
    }
    final charts = <String, BackupProjectsChart>{};
    for (final scope in [
      const ProjectsScope.overview(),
      for (final id in [...companyUuids.keys]..sort())
        ProjectsScope.company(id),
      for (final id in [...projectUuids.keys]..sort())
        ProjectsScope.project(id),
    ]) {
      final screen = screens[scope];
      if (screen == null) continue;
      final place = switch ((scope.companyId, scope.projectId)) {
        (final id?, _) => BackupChartPlace.company(companyUuids[id]!),
        (_, final id?) => BackupChartPlace.project(projectUuids[id]!),
        _ => const BackupChartPlace.overview(),
      };
      for (final element in readList(screen, 'charts')) {
        final item = readMap(element);
        final chart = ProjectsChart(
          readNamed(ProjectsChartKind.values, item['kind']),
          uuid: readString(item, 'uuid'),
          period: readNamed(ChartPeriod.values, item['period']),
        );
        if (!chart.kind.availableFor(scope)) damaged();
        charts.putIfAbsent(
          chart.uuid,
          () => BackupProjectsChart(place: place, chart: chart),
        );
      }
    }

    ProjectsSettings? settings;
    for (final record in stores[settingsStore] ?? const <BackupRecord>[]) {
      if (record.key != settingsKey) damaged();
      settings = ProjectsSettings(
        currency:
            FinanceCurrency.fromCode(record.value['currency']) ?? damaged(),
      );
    }
    return ProjectsBackup(
      companies: [...companies.values],
      projects: [...projects.values],
      entries: [...entries.values]..sort((a, b) => a.date.compareTo(b.date)),
      payments: [...payments.values]..sort((a, b) => a.date.compareTo(b.date)),
      charts: [...charts.values],
      settings: settings,
    );
  }

  /// The database's stores that hold Projects' data for the user, which a
  /// backup carries.
  static const companiesStore = 'companies';
  static const projectsStore = 'projects';
  static const hoursStore = 'hours';
  static const paymentsStore = 'payments';
  static const chartsStore = 'projectsCharts';
  static const settingsStore = 'projectsSettings';

  /// The key of the settings' one record.
  static const settingsKey = 'settings';

  /// [data]'s records in the Projects stores, keyed and saved exactly as
  /// the database keeps them, for an export. Only what reads back:
  /// projects and payments of the companies that are there (payments for
  /// their company's projects), hours of such projects, charts of screens
  /// that are there.
  static Map<String, List<BackupRecord>> storesOf(ProjectsData data) {
    final companyIds = {for (final company in data.companies) company.id};
    final projects = [
      for (final project in data.projects)
        if (companyIds.contains(project.companyId)) project,
    ];
    final projectCompanies = {
      for (final project in projects) project.id: project.companyId,
    };
    return {
      companiesStore: [
        for (final company in data.companies)
          BackupRecord(company.id!, company.toJson()),
      ],
      projectsStore: [
        for (final project in projects)
          BackupRecord(project.id!, project.toJson()),
      ],
      hoursStore: [
        for (final entry in data.entries)
          if (projectCompanies.containsKey(entry.projectId))
            BackupRecord(entry.id!, entry.toJson()),
      ],
      paymentsStore: [
        for (final payment in data.payments)
          if (companyIds.contains(payment.companyId))
            BackupRecord(
              payment.id!,
              payment
                  .copyWith(
                    projects: [
                      for (final part in payment.projects)
                        if (projectCompanies[part.projectId] ==
                            payment.companyId)
                          part,
                    ],
                  )
                  .toJson(),
            ),
      ],
      chartsStore: [
        for (final scope in [
          const ProjectsScope.overview(),
          for (final company in data.companies)
            ProjectsScope.company(company.id!),
          for (final project in projects) ProjectsScope.project(project.id!),
        ])
          if (data.charts[scope] case final charts?)
            BackupRecord(scope.key, ProjectsChart.listToJson(charts)),
      ],
      settingsStore: [
        if (data.settings case final settings?)
          BackupRecord(settingsKey, settings.toJson()),
      ],
    };
  }

  /// Without ids, which belong to a device.
  final List<Company> companies;
  final List<BackupProject> projects;

  /// By date.
  final List<BackupHours> entries;

  /// By date.
  final List<BackupPayment> payments;

  /// The overview's charts first, then each company's, then each
  /// project's, each screen in order.
  final List<BackupProjectsChart> charts;

  /// Null when the user hadn't picked a currency.
  final ProjectsSettings? settings;
}

double? _optionalPositive(Map<String, Object?> json, String key) =>
    json[key] == null ? null : readPositive(json, key);

/// What importing a backup would add to this device and what it leaves.
/// Companies, projects, hours, payments and charts are matched by uuid, and
/// anything this device doesn't have is added; nothing here is removed or
/// changed. Hours and payments of a project that's archived here are left
/// out, and so is a chart whose screen already shows its kind. The backup's
/// currency is taken only when this device hasn't picked one.
class ProjectsImport {
  const ProjectsImport({
    required this.newCompanies,
    required this.companiesHere,
    required this.newProjects,
    required this.projectsHere,
    required this.newEntries,
    required this.entriesHere,
    required this.newPayments,
    required this.paymentsHere,
    required this.archivedLeftOut,
    required this.newCharts,
    required this.chartsHere,
    required this.chartsLeftOut,
    required this.settings,
    required this.names,
  });

  /// Works out what importing [backup] into [here] would do.
  factory ProjectsImport.plan(ProjectsBackup backup, ProjectsData here) {
    final companyIds = {for (final company in here.companies) company.uuid};
    final projectIds = {for (final project in here.projects) project.uuid};
    final entryIds = {for (final entry in here.entries) entry.uuid};
    final paymentIds = {for (final payment in here.payments) payment.uuid};

    // Each screen here by its place, with the kinds it shows.
    final companyUuid = {
      for (final company in here.companies) company.id: company.uuid,
    };
    final projectUuid = {
      for (final project in here.projects) project.id: project.uuid,
    };
    final chartIds = <String>{};
    final kinds = <BackupChartPlace, Set<ProjectsChartKind>>{};
    for (final MapEntry(key: scope, value: charts) in here.charts.entries) {
      final place = switch ((scope.companyId, scope.projectId)) {
        (final id?, _) => switch (companyUuid[id]) {
          final uuid? => BackupChartPlace.company(uuid),
          null => null,
        },
        (_, final id?) => switch (projectUuid[id]) {
          final uuid? => BackupChartPlace.project(uuid),
          null => null,
        },
        _ => const BackupChartPlace.overview(),
      };
      if (place == null) continue;
      for (final chart in charts) {
        chartIds.add(chart.uuid);
        kinds.putIfAbsent(place, () => {}).add(chart.kind);
      }
    }
    final newCharts = <BackupProjectsChart>[];
    final chartsLeftOut = <BackupProjectsChart>[];
    var chartsHere = 0;
    for (final item in backup.charts) {
      if (chartIds.contains(item.chart.uuid)) {
        chartsHere++;
      } else if (kinds.putIfAbsent(item.place, () => {}).add(item.chart.kind)) {
        newCharts.add(item);
      } else {
        chartsLeftOut.add(item);
      }
    }

    final newCompanies = [
      for (final company in backup.companies)
        if (!companyIds.contains(company.uuid)) company,
    ];
    final newProjects = [
      for (final project in backup.projects)
        if (!projectIds.contains(project.uuid)) project,
    ];

    // What this device doesn't have, but for the projects archived here.
    final archived = {
      for (final project in here.projects)
        if (project.isArchived) project.uuid,
    };
    final archivedLeftOut = <String, ({int entries, int payments})>{};
    void leaveOut(String project, {int entries = 0, int payments = 0}) {
      final counts = archivedLeftOut[project] ?? (entries: 0, payments: 0);
      archivedLeftOut[project] = (
        entries: counts.entries + entries,
        payments: counts.payments + payments,
      );
    }

    final newEntries = <BackupHours>[];
    var entriesHere = 0;
    for (final entry in backup.entries) {
      if (entryIds.contains(entry.uuid)) {
        entriesHere++;
      } else if (archived.contains(entry.projectUuid)) {
        leaveOut(entry.projectUuid, entries: 1);
      } else {
        newEntries.add(entry);
      }
    }
    final newPayments = <BackupPayment>[];
    var paymentsHere = 0;
    for (final payment in backup.payments) {
      final locked = payment.projects
          .map((part) => part.$1)
          .where(archived.contains)
          .firstOrNull;
      if (paymentIds.contains(payment.uuid)) {
        paymentsHere++;
      } else if (locked != null) {
        leaveOut(locked, payments: 1);
      } else {
        newPayments.add(payment);
      }
    }
    return ProjectsImport(
      newCompanies: newCompanies,
      companiesHere: backup.companies.length - newCompanies.length,
      newProjects: newProjects,
      projectsHere: backup.projects.length - newProjects.length,
      newEntries: newEntries,
      entriesHere: entriesHere,
      newPayments: newPayments,
      paymentsHere: paymentsHere,
      archivedLeftOut: archivedLeftOut,
      newCharts: newCharts,
      chartsHere: chartsHere,
      chartsLeftOut: chartsLeftOut,
      settings: here.settings == null ? backup.settings : null,
      names: {
        for (final company in here.companies) company.uuid: company.name,
        for (final project in here.projects) project.uuid: project.name,
        for (final company in backup.companies) company.uuid: company.name,
        for (final project in backup.projects) project.uuid: project.name,
      },
    );
  }

  /// Companies this device doesn't have (by uuid), to add.
  final List<Company> newCompanies;

  /// The backup's companies this device has already.
  final int companiesHere;
  final List<BackupProject> newProjects;
  final int projectsHere;
  final List<BackupHours> newEntries;
  final int entriesHere;
  final List<BackupPayment> newPayments;
  final int paymentsHere;

  /// How many lines of hours and payments are left out because their
  /// project (by uuid) is archived on this device. A payment of several
  /// counts for the first one archived.
  final Map<String, ({int entries, int payments})> archivedLeftOut;

  /// Charts to add at the end of their screens.
  final List<BackupProjectsChart> newCharts;
  final int chartsHere;

  /// Charts whose screen already shows their kind.
  final List<BackupProjectsChart> chartsLeftOut;

  /// The currency to take, when this device hasn't picked one.
  final ProjectsSettings? settings;

  /// Every company's and project's name (here and in the backup) by uuid,
  /// for the dialog.
  final Map<String, String> names;

  /// Whether there's nothing to add (a currency alone isn't imported).
  bool get isEmpty =>
      newCompanies.isEmpty &&
      newProjects.isEmpty &&
      newEntries.isEmpty &&
      newPayments.isEmpty &&
      newCharts.isEmpty;
}

/// What an import added.
typedef ImportedProjects = ({
  int companies,
  int projects,
  int entries,
  int payments,
  int charts,
});
