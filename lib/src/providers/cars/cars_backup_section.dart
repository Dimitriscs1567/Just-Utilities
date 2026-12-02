import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/cars/cars_backup.dart';
import '../../models/shared/backup_file.dart';
import '../../models/shared/year_month.dart';
import '../../services/backup/backup_section.dart';
import '../../utils/formatting.dart';
import '../shared/formats_providers.dart';
import 'cars_providers.dart';

/// The Cars part of the backup: the stores of cars, months of km, sets of
/// tyres, fittings, charts and the currency of the totals.
class CarsBackupSection implements BackupSection {
  CarsBackupSection(this._ref);

  final Ref _ref;

  @override
  String get key => 'cars';

  @override
  Future<Map<String, List<BackupRecord>>> export() async =>
      CarsBackup.storesOf(await _ref.read(carsRepositoryProvider).data());

  @override
  Future<SectionImport> plan(Map<String, List<BackupRecord>> stores) async {
    final backup = CarsBackup.fromStores(stores);
    final here = await _ref.read(carsRepositoryProvider).data();
    return _CarsSectionImport(_ref, CarsImport.plan(backup, here));
  }
}

class _CarsSectionImport implements SectionImport {
  _CarsSectionImport(this._ref, this._plan);

  final Ref _ref;
  final CarsImport _plan;

  Formats get _formats => _ref.read(formatsProvider);

  @override
  bool get isEmpty => _plan.isEmpty;

  /// "the overview", "Volvo V60's Kilometers tab", "Volvo V60's Tyres tab".
  String _screen(String? carUuid, {required bool tyres}) => switch (carUuid) {
    final uuid? =>
      "${_plan.car(uuid).name}'s ${tyres ? 'Tyres' : 'Kilometers'} tab",
    null => 'the overview',
  };

  /// [count], then up to three [names]: "1 car: Volvo V60".
  static String _named(String count, List<String> names) =>
      names.length > 3 ? count : '$count: ${names.join(', ')}';

  /// "33 months of km, Mar 2024 – Nov 2026".
  String _months(String count, List<YearMonth> months) {
    final sorted = [...months]..sort();
    final first = _formats.month(sorted.first);
    final last = _formats.month(sorted.last);
    return first == last ? '$count, $first' : '$count, $first – $last';
  }

  String _cars(int count) => _formats.count(count, 'car', 'cars');

  String _km(int count) => _formats.count(count, 'month of km', 'months of km');

  String _tyres(int count) => _formats.count(count, 'tyre set', 'tyre sets');

  String _fittings(int count) => _formats.count(count, 'fitting', 'fittings');

  String _charts(int count) => _formats.count(count, 'chart', 'charts');

  @override
  List<String> get adds {
    final plan = _plan;
    return [
      if (plan.newCars.isNotEmpty)
        _named(_cars(plan.newCars.length), [
          for (final car in plan.newCars) car.name,
        ]),
      if (plan.newKm.isNotEmpty)
        _months(_km(plan.newKm.length), [
          for (final entry in plan.newKm) entry.month,
        ]),
      if (plan.newTyres.isNotEmpty)
        _named(_tyres(plan.newTyres.length), [
          for (final tyre in plan.newTyres) tyre.name,
        ]),
      if (plan.newFittings.isNotEmpty)
        _months(_fittings(plan.newFittings.length), [
          for (final fitting in plan.newFittings) YearMonth.of(fitting.date),
        ]),
      if (plan.newCharts.isNotEmpty)
        _named(_charts(plan.newCharts.length), [
          for (final item in plan.newCharts)
            '${item.chart.kind.title} on '
                '${_screen(item.carUuid, tyres: item.tyres)}',
        ]),
    ];
  }

  @override
  List<String> get alreadyHere {
    final plan = _plan;
    return [
      if (plan.carsHere > 0) _cars(plan.carsHere),
      if (plan.kmHere > 0) _km(plan.kmHere),
      if (plan.tyresHere > 0) _tyres(plan.tyresHere),
      if (plan.fittingsHere > 0) _fittings(plan.fittingsHere),
      if (plan.chartsHere > 0) _charts(plan.chartsHere),
    ];
  }

  @override
  List<String> get leftOut {
    final formats = _formats;
    final plan = _plan;
    return [
      ...switch (plan.kmLeftOut) {
        final all when all.length <= 3 => [
          for (final (entry, why) in all)
            "${formats.month(entry.month)}'s km of "
                '${plan.car(entry.carUuid).name}, '
                '${switch (why) {
                  CarsLeftOut.taken => 'as this device has another for that month.',
                  CarsLeftOut.beforeBought => 'as it was bought in ${formats.month(YearMonth.of(plan.car(entry.carUuid).bought))} on this device.',
                }}',
        ],
        final all => [
          '${_km(all.length)} for months their car has km for on this '
              'device, or from before it was bought here.',
        ],
      },
      ...switch (plan.fittingsLeftOut) {
        final all when all.length <= 3 => [
          for (final (fitting, why) in all)
            'The fitting of ${formats.date(fitting.date)} on '
                '${plan.car(fitting.carUuid).name}, '
                '${switch (why) {
                  CarsLeftOut.taken => 'as this device has another that day.',
                  CarsLeftOut.beforeBought => 'as it was bought on ${formats.date(plan.car(fitting.carUuid).bought)} on this device.',
                }}',
        ],
        final all => [
          '${_fittings(all.length)} on days their car has one on this '
              'device, or from before it was bought here.',
        ],
      },
      ...switch (plan.chartsLeftOut) {
        final all when all.length <= 3 => [
          for (final item in all)
            '${item.chart.kind.title}, which '
                '${_screen(item.carUuid, tyres: item.tyres)} already shows.',
        ],
        final all => [
          '${_charts(all.length)} whose screen already shows that kind.',
        ],
      },
    ];
  }

  @override
  Future<List<String>> apply() async {
    final added = await _ref.read(carsRepositoryProvider).importBackup(_plan);
    return [
      if (added.cars > 0) _cars(added.cars),
      if (added.km > 0) _km(added.km),
      if (added.tyres > 0) _tyres(added.tyres),
      if (added.fittings > 0) _fittings(added.fittings),
      if (added.charts > 0) _charts(added.charts),
    ];
  }
}

/// What the Cars part of a backup holds now, for Settings: "2 cars", "33
/// months of km", "3 tyre sets", "7 fittings". Null while it loads.
final carsBackupSummaryProvider = Provider<List<String>?>((ref) {
  final cars = ref.watch(carsProvider).value;
  final km = ref.watch(carKmProvider).value;
  final tyres = ref.watch(carTyresProvider).value;
  final fittings = ref.watch(carFittingsProvider).value;
  final charts = ref.watch(allCarsChartsProvider).value;
  final settings = ref.watch(carsSettingsProvider);
  if (cars == null ||
      km == null ||
      tyres == null ||
      fittings == null ||
      charts == null ||
      settings.isLoading) {
    return null;
  }
  return carsDataSummary(
    CarsData(
      cars: cars,
      km: km,
      tyres: tyres,
      fittings: fittings,
      charts: charts,
      settings: settings.value,
    ),
    ref.watch(formatsProvider),
  );
});

/// What Cars keeps on this device now, for the dialog that removes it from
/// home (see [carsDataSummary]).
Future<List<String>> carsSummary(Ref ref) async => carsDataSummary(
  await ref.read(carsRepositoryProvider).data(),
  ref.read(formatsProvider),
);

/// What [data] holds: "2 cars", "33 months of km", "3 tyre sets", "7
/// fittings", "3 charts", leaving out what there's none of.
List<String> carsDataSummary(CarsData data, Formats formats) {
  final charts = data.charts.values.fold(0, (sum, list) => sum + list.length);
  return [
    if (data.cars.isNotEmpty) formats.count(data.cars.length, 'car', 'cars'),
    if (data.km.isNotEmpty)
      formats.count(data.km.length, 'month of km', 'months of km'),
    if (data.tyres.isNotEmpty)
      formats.count(data.tyres.length, 'tyre set', 'tyre sets'),
    if (data.fittings.isNotEmpty)
      formats.count(data.fittings.length, 'fitting', 'fittings'),
    if (charts > 0) formats.count(charts, 'chart', 'charts'),
  ];
}
