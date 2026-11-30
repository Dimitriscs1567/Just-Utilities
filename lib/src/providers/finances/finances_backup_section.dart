import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/finances/finances_backup.dart';
import '../../models/shared/backup_file.dart';
import '../../models/shared/year_month.dart';
import '../../services/backup/backup_section.dart';
import '../../utils/formatting.dart';
import '../shared/formats_providers.dart';
import 'finances_providers.dart';

/// The Finances part of the backup: the stores of balances, salaries, charts
/// and the currency of the totals.
class FinancesBackupSection implements BackupSection {
  FinancesBackupSection(this._ref);

  final Ref _ref;

  @override
  String get key => 'finances';

  @override
  Future<Map<String, List<BackupRecord>>> export() async =>
      FinancesBackup.storesOf(
        await _ref.read(financesRepositoryProvider).data(),
      );

  @override
  Future<SectionImport> plan(Map<String, List<BackupRecord>> stores) async {
    final backup = FinancesBackup.fromStores(stores);
    final here = await _ref.read(financesRepositoryProvider).data();
    return _FinancesSectionImport(_ref, FinancesImport.plan(backup, here));
  }
}

class _FinancesSectionImport implements SectionImport {
  _FinancesSectionImport(this._ref, this._plan);

  final Ref _ref;
  final FinancesImport _plan;

  Formats get _formats => _ref.read(formatsProvider);

  @override
  bool get isEmpty => _plan.isEmpty;

  @override
  List<String> get adds {
    final formats = _formats;
    final plan = _plan;
    return [
      if (plan.newBalances.isNotEmpty)
        _months(formats.count(plan.newBalances.length, 'balance', 'balances'), [
          for (final balance in plan.newBalances) balance.month,
        ]),
      if (plan.newSalaries.isNotEmpty)
        _months(formats.count(plan.newSalaries.length, 'salary', 'salaries'), [
          for (final salary in plan.newSalaries) salary.month,
        ]),
      if (plan.newCharts.isNotEmpty)
        switch (formats.count(plan.newCharts.length, 'chart', 'charts')) {
          final count when plan.newCharts.length > 3 => count,
          final count =>
            '$count: ${[for (final chart in plan.newCharts) '${chart.kind.title} on ${chart.kind.tab.title}'].join(', ')}',
        },
    ];
  }

  /// "82 balances, Jan 2020 – Oct 2026"; "1 balance, Oct 2026".
  String _months(String count, List<YearMonth> months) {
    final sorted = [...months]..sort();
    final first = _formats.monthYear(sorted.first.firstDay);
    final last = _formats.monthYear(sorted.last.firstDay);
    return first == last ? '$count, $first' : '$count, $first – $last';
  }

  @override
  List<String> get alreadyHere {
    final formats = _formats;
    final plan = _plan;
    return [
      if (plan.balancesHere > 0)
        formats.count(plan.balancesHere, 'balance', 'balances'),
      if (plan.salariesHere > 0)
        formats.count(plan.salariesHere, 'salary', 'salaries'),
      if (plan.chartsHere > 0)
        formats.count(plan.chartsHere, 'chart', 'charts'),
    ];
  }

  @override
  List<String> get leftOut {
    final formats = _formats;
    final plan = _plan;
    String month(YearMonth month) => formats.monthYear(month.firstDay);
    return [
      ...switch (plan.balancesLeftOut) {
        final all when all.length <= 3 => [
          for (final balance in all)
            "${month(balance.month)}'s balance, as this device has another "
                'for that month.',
        ],
        final all => [
          '${formats.count(all.length, 'balance', 'balances')} for months '
              'this device has others for.',
        ],
      },
      ...switch (plan.salariesLeftOut) {
        final all when all.length <= 3 => [
          for (final salary in all)
            "${month(salary.month)}'s salary, as this device has another for "
                'that month.',
        ],
        final all => [
          '${formats.count(all.length, 'salary', 'salaries')} for months '
              'this device has others for.',
        ],
      },
      ...switch (plan.chartsLeftOut) {
        final all when all.length <= 3 => [
          for (final chart in all)
            '${chart.kind.title}, which the ${chart.kind.tab.title} tab '
                'already shows.',
        ],
        final all => [
          '${formats.count(all.length, 'chart', 'charts')} whose tab already '
              'shows that kind.',
        ],
      },
    ];
  }

  @override
  Future<List<String>> apply() async {
    final added = await _ref
        .read(financesRepositoryProvider)
        .importBackup(_plan);
    final formats = _formats;
    return [
      if (added.balances > 0)
        formats.count(added.balances, 'balance', 'balances'),
      if (added.salaries > 0)
        formats.count(added.salaries, 'salary', 'salaries'),
      if (added.charts > 0) formats.count(added.charts, 'chart', 'charts'),
    ];
  }
}

/// What the Finances part of a backup holds now, for Settings: "82
/// balances", "85 salaries", "2 charts". Null while it loads.
final financesBackupSummaryProvider = Provider<List<String>?>((ref) {
  final balances = ref.watch(balancesProvider).value;
  final salaries = ref.watch(salariesProvider).value;
  final charts = ref.watch(allFinanceChartsProvider).value;
  final settings = ref.watch(financesSettingsProvider);
  if (balances == null ||
      salaries == null ||
      charts == null ||
      settings.isLoading) {
    return null;
  }
  return financesDataSummary(
    FinancesData(
      balances: balances,
      salaries: salaries,
      charts: charts,
      settings: settings.value,
    ),
    ref.watch(formatsProvider),
  );
});

/// What Finances keeps on this device now, for the dialog that removes it
/// from home (see [financesDataSummary]).
Future<List<String>> financesSummary(Ref ref) async => financesDataSummary(
  await ref.read(financesRepositoryProvider).data(),
  ref.read(formatsProvider),
);

/// What [data] holds: "82 balances", "85 salaries", "2 charts", leaving out
/// what there's none of.
List<String> financesDataSummary(FinancesData data, Formats formats) {
  final charts = data.charts.values.fold(0, (sum, list) => sum + list.length);
  return [
    if (data.balances.isNotEmpty)
      formats.count(data.balances.length, 'balance', 'balances'),
    if (data.salaries.isNotEmpty)
      formats.count(data.salaries.length, 'salary', 'salaries'),
    if (charts > 0) formats.count(charts, 'chart', 'charts'),
  ];
}
