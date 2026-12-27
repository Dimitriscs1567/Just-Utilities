import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/projects/projects_backup.dart';
import '../../models/shared/backup_file.dart';
import '../../models/shared/local_date.dart';
import '../../services/backup/backup_section.dart';
import '../../utils/formatting.dart';
import '../shared/formats_providers.dart';
import 'projects_providers.dart';

/// The Projects part of the backup: the stores of companies, projects,
/// hours, payments, charts and the currency of the totals.
class ProjectsBackupSection implements BackupSection {
  ProjectsBackupSection(this._ref);

  final Ref _ref;

  @override
  String get key => 'projects';

  @override
  Future<Map<String, List<BackupRecord>>> export() async =>
      ProjectsBackup.storesOf(
        await _ref.read(projectsRepositoryProvider).data(),
      );

  @override
  Future<SectionImport> plan(Map<String, List<BackupRecord>> stores) async {
    final backup = ProjectsBackup.fromStores(stores);
    final here = await _ref.read(projectsRepositoryProvider).data();
    return _ProjectsSectionImport(_ref, ProjectsImport.plan(backup, here));
  }
}

class _ProjectsSectionImport implements SectionImport {
  _ProjectsSectionImport(this._ref, this._plan);

  final Ref _ref;
  final ProjectsImport _plan;

  Formats get _formats => _ref.read(formatsProvider);

  @override
  bool get isEmpty => _plan.isEmpty;

  /// "the overview", "AI4's page".
  String _screen(BackupChartPlace place) =>
      switch (place.companyUuid ?? place.projectUuid) {
        final uuid? => "${_plan.names[uuid]}'s page",
        null => 'the overview',
      };

  /// [count], then up to three [names]: "1 company: AI4".
  static String _named(String count, List<String> names) =>
      names.length > 3 ? count : '$count: ${names.join(', ')}';

  /// "91 lines of hours, Mar 2025 – Nov 2026".
  String _dates(String count, List<LocalDate> dates) {
    final sorted = [...dates]..sort();
    final first = _formats.monthYear(sorted.first);
    final last = _formats.monthYear(sorted.last);
    return first == last ? '$count, $first' : '$count, $first – $last';
  }

  @override
  List<String> get adds {
    final formats = _formats;
    final plan = _plan;
    return [
      if (plan.newCompanies.isNotEmpty)
        _named(
          formats.count(plan.newCompanies.length, 'company', 'companies'),
          [for (final company in plan.newCompanies) company.name],
        ),
      if (plan.newProjects.isNotEmpty)
        _named(formats.count(plan.newProjects.length, 'project', 'projects'), [
          for (final project in plan.newProjects) project.name,
        ]),
      if (plan.newEntries.isNotEmpty)
        _dates(
          formats.count(
            plan.newEntries.length,
            'line of hours',
            'lines of hours',
          ),
          [for (final entry in plan.newEntries) entry.date],
        ),
      if (plan.newPayments.isNotEmpty)
        _dates(formats.count(plan.newPayments.length, 'payment', 'payments'), [
          for (final payment in plan.newPayments) payment.date,
        ]),
      if (plan.newCharts.isNotEmpty)
        _named(formats.count(plan.newCharts.length, 'chart', 'charts'), [
          for (final item in plan.newCharts)
            '${item.chart.kind.title} on ${_screen(item.place)}',
        ]),
    ];
  }

  @override
  List<String> get alreadyHere {
    final formats = _formats;
    final plan = _plan;
    return [
      if (plan.companiesHere > 0)
        formats.count(plan.companiesHere, 'company', 'companies'),
      if (plan.projectsHere > 0)
        formats.count(plan.projectsHere, 'project', 'projects'),
      if (plan.entriesHere > 0)
        formats.count(plan.entriesHere, 'line of hours', 'lines of hours'),
      if (plan.paymentsHere > 0)
        formats.count(plan.paymentsHere, 'payment', 'payments'),
      if (plan.chartsHere > 0)
        formats.count(plan.chartsHere, 'chart', 'charts'),
    ];
  }

  /// "3 lines of hours and 1 payment": [counts] added up.
  String _locked(Iterable<({int entries, int payments})> counts) {
    final entries = counts.fold(0, (sum, count) => sum + count.entries);
    final payments = counts.fold(0, (sum, count) => sum + count.payments);
    return joinWithAnd([
      if (entries > 0)
        _formats.count(entries, 'line of hours', 'lines of hours'),
      if (payments > 0) _formats.count(payments, 'payment', 'payments'),
    ]);
  }

  @override
  List<String> get leftOut {
    final archived = _plan.archivedLeftOut;
    return [
      if (archived.length <= 3)
        for (final MapEntry(key: uuid, value: counts) in archived.entries)
          '${_locked([counts])} for ${_plan.names[uuid]}, as it\'s archived on '
              'this device.'
      else
        '${_locked(archived.values)} for projects archived on this device.',
      ...switch (_plan.chartsLeftOut) {
        final all when all.length <= 3 => [
          for (final item in all)
            '${item.chart.kind.title}, which ${_screen(item.place)} already '
                'shows.',
        ],
        final all => [
          '${_formats.count(all.length, 'chart', 'charts')} whose screen '
              'already shows that kind.',
        ],
      },
    ];
  }

  @override
  Future<List<String>> apply() async {
    final added = await _ref
        .read(projectsRepositoryProvider)
        .importBackup(_plan);
    final formats = _formats;
    return [
      if (added.companies > 0)
        formats.count(added.companies, 'company', 'companies'),
      if (added.projects > 0)
        formats.count(added.projects, 'project', 'projects'),
      if (added.entries > 0)
        formats.count(added.entries, 'line of hours', 'lines of hours'),
      if (added.payments > 0)
        formats.count(added.payments, 'payment', 'payments'),
      if (added.charts > 0) formats.count(added.charts, 'chart', 'charts'),
    ];
  }
}

/// What the Projects part of a backup holds now, for Settings: "1
/// company", "5 projects", "91 lines of hours", "2 payments". Null while it
/// loads.
final projectsBackupSummaryProvider = Provider<List<String>?>((ref) {
  final companies = ref.watch(companiesProvider).value;
  final projects = ref.watch(projectsProvider).value;
  final entries = ref.watch(hoursEntriesProvider).value;
  final payments = ref.watch(paymentsProvider).value;
  final charts = ref.watch(allProjectsChartsProvider).value;
  final settings = ref.watch(projectsSettingsProvider);
  if (companies == null ||
      projects == null ||
      entries == null ||
      payments == null ||
      charts == null ||
      settings.isLoading) {
    return null;
  }
  return projectsDataSummary(
    ProjectsData(
      companies: companies,
      projects: projects,
      entries: entries,
      payments: payments,
      charts: charts,
      settings: settings.value,
    ),
    ref.watch(formatsProvider),
  );
});

/// What Projects keeps on this device now, for the dialog that removes it
/// from home (see [projectsDataSummary]).
Future<List<String>> projectsSummary(Ref ref) async => projectsDataSummary(
  await ref.read(projectsRepositoryProvider).data(),
  ref.read(formatsProvider),
);

/// What [data] holds: "1 company", "5 projects", "91 lines of hours", "2
/// payments", "3 charts", leaving out what there's none of.
List<String> projectsDataSummary(ProjectsData data, Formats formats) {
  final charts = data.charts.values.fold(0, (sum, list) => sum + list.length);
  return [
    if (data.companies.isNotEmpty)
      formats.count(data.companies.length, 'company', 'companies'),
    if (data.projects.isNotEmpty)
      formats.count(data.projects.length, 'project', 'projects'),
    if (data.entries.isNotEmpty)
      formats.count(data.entries.length, 'line of hours', 'lines of hours'),
    if (data.payments.isNotEmpty)
      formats.count(data.payments.length, 'payment', 'payments'),
    if (charts > 0) formats.count(charts, 'chart', 'charts'),
  ];
}
