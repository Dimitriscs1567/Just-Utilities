import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/rent/rent_backup.dart';
import '../../models/shared/backup_file.dart';
import '../../models/shared/year_month.dart';
import '../../services/backup/backup_section.dart';
import '../../utils/formatting.dart';
import '../shared/formats_providers.dart';
import 'rent_providers.dart';

/// The Rent part of the backup: the stores of rents, rent changes,
/// payments, charts and the currency of the totals.
class RentBackupSection implements BackupSection {
  RentBackupSection(this._ref);

  final Ref _ref;

  @override
  String get key => 'rent';

  @override
  Future<Map<String, List<BackupRecord>>> export() async =>
      RentBackup.storesOf(await _ref.read(rentRepositoryProvider).data());

  @override
  Future<SectionImport> plan(Map<String, List<BackupRecord>> stores) async {
    final backup = RentBackup.fromStores(stores);
    final here = await _ref.read(rentRepositoryProvider).data();
    return _RentSectionImport(_ref, RentImport.plan(backup, here));
  }
}

class _RentSectionImport implements SectionImport {
  _RentSectionImport(this._ref, this._plan);

  final Ref _ref;
  final RentImport _plan;

  Formats get _formats => _ref.read(formatsProvider);

  @override
  bool get isEmpty => _plan.isEmpty;

  /// "the overview", "Apartment's page".
  String _screen(String? rentUuid) => switch (rentUuid) {
    final uuid? => "${_plan.rent(uuid).name}'s page",
    null => 'the overview',
  };

  /// [count], then up to three [names]: "1 rent: Apartment".
  static String _named(String count, List<String> names) =>
      names.length > 3 ? count : '$count: ${names.join(', ')}';

  /// "16 payments, Sep 2025 – Nov 2026".
  String _months(String count, List<YearMonth> months) {
    final sorted = [...months]..sort();
    final first = _formats.month(sorted.first);
    final last = _formats.month(sorted.last);
    return first == last ? '$count, $first' : '$count, $first – $last';
  }

  String _changes(int count) =>
      _formats.count(count, 'rent change', 'rent changes');

  String _payments(int count) => _formats.count(count, 'payment', 'payments');

  @override
  List<String> get adds {
    final formats = _formats;
    final plan = _plan;
    return [
      if (plan.newRents.isNotEmpty)
        _named(formats.count(plan.newRents.length, 'rent', 'rents'), [
          for (final rent in plan.newRents) rent.name,
        ]),
      if (plan.newChanges.isNotEmpty)
        _months(_changes(plan.newChanges.length), [
          for (final change in plan.newChanges) change.month,
        ]),
      if (plan.newPayments.isNotEmpty)
        _months(_payments(plan.newPayments.length), [
          for (final payment in plan.newPayments) YearMonth.of(payment.date),
        ]),
      if (plan.newCharts.isNotEmpty)
        _named(formats.count(plan.newCharts.length, 'chart', 'charts'), [
          for (final item in plan.newCharts)
            '${item.chart.kind.title} on ${_screen(item.rentUuid)}',
        ]),
    ];
  }

  @override
  List<String> get alreadyHere {
    final formats = _formats;
    final plan = _plan;
    return [
      if (plan.rentsHere > 0) formats.count(plan.rentsHere, 'rent', 'rents'),
      if (plan.changesHere > 0) _changes(plan.changesHere),
      if (plan.paymentsHere > 0) _payments(plan.paymentsHere),
      if (plan.chartsHere > 0)
        formats.count(plan.chartsHere, 'chart', 'charts'),
    ];
  }

  @override
  List<String> get leftOut {
    final formats = _formats;
    final plan = _plan;
    return [
      for (final MapEntry(key: uuid, value: counts)
          in plan.otherCurrency.entries)
        "${plan.rent(uuid).name}'s ${joinWithAnd([if (counts.payments > 0) _payments(counts.payments), if (counts.changes > 0) _changes(counts.changes)])}, as it's in ${plan.localRents[uuid]!.currency.code} on this "
            'device and in ${plan.backupRents[uuid]!.currency.code} in the '
            'backup.',
      ...switch (plan.changesLeftOut) {
        final all when all.length <= 3 => [
          for (final (change, why) in all)
            "${formats.month(change.month)}'s rent change of "
                '${plan.rent(change.rentUuid).name}, '
                '${switch (why) {
                  ChangeLeftOut.monthTaken => 'as this device has another for that month.',
                  ChangeLeftOut.notAfterFirstMonth => 'as it starts in ${formats.month(plan.rent(change.rentUuid).firstMonth)} on this device.',
                }}',
        ],
        final all => [
          '${_changes(all.length)} for months that have one on this device, '
              "or that aren't after their rent's first month here.",
        ],
      },
      ...switch (plan.chartsLeftOut) {
        final all when all.length <= 3 => [
          for (final item in all)
            '${item.chart.kind.title}, which ${_screen(item.rentUuid)} '
                'already shows.',
        ],
        final all => [
          '${formats.count(all.length, 'chart', 'charts')} whose screen '
              'already shows that kind.',
        ],
      },
    ];
  }

  @override
  Future<List<String>> apply() async {
    final added = await _ref.read(rentRepositoryProvider).importBackup(_plan);
    final formats = _formats;
    return [
      if (added.rents > 0) formats.count(added.rents, 'rent', 'rents'),
      if (added.changes > 0) _changes(added.changes),
      if (added.payments > 0) _payments(added.payments),
      if (added.charts > 0) formats.count(added.charts, 'chart', 'charts'),
    ];
  }
}

/// What the Rent part of a backup holds now, for Settings: "2 rents", "1
/// rent change", "16 payments". Null while it loads.
final rentBackupSummaryProvider = Provider<List<String>?>((ref) {
  final rents = ref.watch(rentsProvider).value;
  final changes = ref.watch(rentChangesProvider).value;
  final payments = ref.watch(rentPaymentsProvider).value;
  final charts = ref.watch(allRentChartsProvider).value;
  final settings = ref.watch(rentSettingsProvider);
  if (rents == null ||
      changes == null ||
      payments == null ||
      charts == null ||
      settings.isLoading) {
    return null;
  }
  return rentDataSummary(
    RentData(
      rents: rents,
      changes: changes,
      payments: payments,
      charts: charts,
      settings: settings.value,
    ),
    ref.watch(formatsProvider),
  );
});

/// What Rent keeps on this device now, for the dialog that removes it from
/// home (see [rentDataSummary]).
Future<List<String>> rentSummary(Ref ref) async => rentDataSummary(
  await ref.read(rentRepositoryProvider).data(),
  ref.read(formatsProvider),
);

/// What [data] holds: "2 rents", "1 rent change", "16 payments", "3
/// charts", leaving out what there's none of.
List<String> rentDataSummary(RentData data, Formats formats) {
  final charts = data.charts.values.fold(0, (sum, list) => sum + list.length);
  return [
    if (data.rents.isNotEmpty)
      formats.count(data.rents.length, 'rent', 'rents'),
    if (data.changes.isNotEmpty)
      formats.count(data.changes.length, 'rent change', 'rent changes'),
    if (data.payments.isNotEmpty)
      formats.count(data.payments.length, 'payment', 'payments'),
    if (charts > 0) formats.count(charts, 'chart', 'charts'),
  ];
}
