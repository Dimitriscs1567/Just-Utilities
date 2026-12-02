import '../shared/backup_file.dart';
import '../shared/backup_json.dart';
import '../shared/chart_period.dart';
import '../shared/ecb_conversion.dart';
import '../shared/finance_currency.dart';
import '../shared/local_date.dart';
import '../shared/year_month.dart';
import 'rent.dart';
import 'rent_change.dart';
import 'rent_chart.dart';
import 'rent_payment.dart';
import 'rent_settings.dart';

/// Everything Rent keeps for the user at one moment: what a backup holds.
class RentData {
  const RentData({
    required this.rents,
    required this.changes,
    required this.payments,
    required this.charts,
    required this.settings,
  });

  /// In the order they were added.
  final List<Rent> rents;

  /// By month.
  final List<RentChange> changes;

  /// By date.
  final List<RentPayment> payments;

  /// Each screen's charts, in order.
  final Map<RentScope, List<RentChart>> charts;

  /// Null until the user picks a currency on the chip.
  final RentSettings? settings;
}

/// A rent change in a backup, whose rent is named by its uuid.
class BackupRentChange {
  const BackupRentChange({
    required this.uuid,
    required this.rentUuid,
    required this.month,
    required this.amount,
  });

  final String uuid;
  final String rentUuid;
  final YearMonth month;
  final double amount;

  /// The change on this device, where its rent is [rentId].
  RentChange toChange(int rentId) =>
      RentChange(uuid: uuid, rentId: rentId, month: month, amount: amount);
}

/// A payment in a backup, whose rent is named by its uuid.
class BackupRentPayment {
  const BackupRentPayment({
    required this.uuid,
    required this.rentUuid,
    required this.date,
    required this.amount,
    required this.currency,
    required this.conversion,
  });

  final String uuid;
  final String rentUuid;
  final LocalDate date;
  final double amount;
  final FinanceCurrency currency;

  /// Into its rent's currency in the backup; null when it's in that.
  final EcbConversion? conversion;

  /// The payment on this device, where its rent is [rentId].
  RentPayment toPayment(int rentId) => RentPayment(
    uuid: uuid,
    rentId: rentId,
    date: date,
    amount: amount,
    currency: currency,
    conversion: conversion,
  );
}

/// A chart in a backup, on the overview ([rentUuid] null) or on the page of
/// the rent [rentUuid].
class BackupRentChart {
  const BackupRentChart({required this.rentUuid, required this.chart});

  final String? rentUuid;
  final RentChart chart;
}

/// What a backup's Rent stores hold, with each change, payment and chart
/// naming its rent by uuid (the same on every device) instead of by the id
/// it has on the device the backup came from.
class RentBackup {
  const RentBackup({
    required this.rents,
    required this.changes,
    required this.payments,
    required this.charts,
    required this.settings,
  });

  /// Reads the Rent stores of a backup ([stores], in the current version):
  /// the database's records, whose rent ids are the ids of the file's own
  /// rents. Throws [BackupException] when they aren't what the database
  /// keeps: a last month before its first, a change not after its rent's
  /// first month or in a month that has another, a payment converted
  /// though it's in its rent's currency (or not converted though it
  /// isn't). A uuid that comes twice is taken once.
  factory RentBackup.fromStores(Map<String, List<BackupRecord>> stores) {
    final rentUuids = <int, String>{};
    final rents = <String, Rent>{};
    for (final record in stores[rentsStore] ?? const <BackupRecord>[]) {
      final value = record.value;
      final first = readMonth(value, 'firstMonth');
      final last = value['lastMonth'] == null
          ? null
          : readMonth(value, 'lastMonth');
      if (last != null && last.isBefore(first)) damaged();
      final rent = Rent(
        uuid: readString(value, 'uuid'),
        name: readString(value, 'name'),
        currency: FinanceCurrency.fromCode(value['currency']) ?? damaged(),
        firstMonth: first,
        lastMonth: last,
        amount: readPositive(value, 'amount'),
      );
      rentUuids[intKeyOf(record)] = rent.uuid;
      rents.putIfAbsent(rent.uuid, () => rent);
    }
    Rent rentOf(Object? id) => switch (id) {
      final int id => rents[rentUuids[id] ?? damaged()]!,
      _ => damaged(),
    };

    final changes = <String, BackupRentChange>{};
    final months = <(String, YearMonth)>{};
    for (final record in stores[changesStore] ?? const <BackupRecord>[]) {
      intKeyOf(record);
      final value = record.value;
      final rent = rentOf(value['rentId']);
      final change = BackupRentChange(
        uuid: readString(value, 'uuid'),
        rentUuid: rent.uuid,
        month: readMonth(value, 'month'),
        amount: readPositive(value, 'amount'),
      );
      if (changes.containsKey(change.uuid)) continue;
      if (!change.month.isAfter(rent.firstMonth) ||
          !months.add((rent.uuid, change.month))) {
        damaged();
      }
      changes[change.uuid] = change;
    }

    final payments = <String, BackupRentPayment>{};
    for (final record in stores[paymentsStore] ?? const <BackupRecord>[]) {
      intKeyOf(record);
      final value = record.value;
      final rent = rentOf(value['rentId']);
      final currency = FinanceCurrency.fromCode(value['currency']) ?? damaged();
      final EcbConversion? conversion;
      if (value['converted'] == null) {
        if (value['rate'] != null || value['rateDate'] != null) damaged();
        conversion = null;
      } else {
        conversion = EcbConversion(
          amount: readPositive(value, 'converted'),
          rate: readPositive(value, 'rate'),
          date: readDate(value, 'rateDate'),
        );
      }
      if ((currency == rent.currency) != (conversion == null)) damaged();
      final payment = BackupRentPayment(
        uuid: readString(value, 'uuid'),
        rentUuid: rent.uuid,
        date: readDate(value, 'date'),
        amount: readPositive(value, 'amount'),
        currency: currency,
        conversion: conversion,
      );
      payments.putIfAbsent(payment.uuid, () => payment);
    }

    // A screen's record is keyed `overview` or `rent:<id>` (the file's ids).
    final screens = <RentScope, Map<String, Object?>>{};
    for (final record in stores[chartsStore] ?? const <BackupRecord>[]) {
      final scope = switch (record.key) {
        final String key => RentScope.fromKey(key),
        _ => null,
      };
      if (scope == null ||
          (scope.rentId != null && !rentUuids.containsKey(scope.rentId))) {
        damaged();
      }
      screens[scope] = record.value;
    }
    final charts = <String, BackupRentChart>{};
    for (final scope in [
      const RentScope.overview(),
      for (final id in [...rentUuids.keys]..sort()) RentScope.rent(id),
    ]) {
      final screen = screens[scope];
      if (screen == null) continue;
      final rentUuid = switch (scope.rentId) {
        final id? => rentUuids[id]!,
        null => null,
      };
      for (final element in readList(screen, 'charts')) {
        final item = readMap(element);
        final chart = RentChart(
          readNamed(RentChartKind.values, item['kind']),
          uuid: readString(item, 'uuid'),
          period: readNamed(ChartPeriod.values, item['period']),
        );
        charts.putIfAbsent(
          chart.uuid,
          () => BackupRentChart(rentUuid: rentUuid, chart: chart),
        );
      }
    }

    RentSettings? settings;
    for (final record in stores[settingsStore] ?? const <BackupRecord>[]) {
      if (record.key != settingsKey) damaged();
      settings = RentSettings(
        currency:
            FinanceCurrency.fromCode(record.value['currency']) ?? damaged(),
      );
    }
    return RentBackup(
      rents: [...rents.values],
      changes: [...changes.values]..sort((a, b) => a.month.compareTo(b.month)),
      payments: [...payments.values]..sort((a, b) => a.date.compareTo(b.date)),
      charts: [...charts.values],
      settings: settings,
    );
  }

  /// The database's stores that hold Rent's data for the user, which a
  /// backup carries.
  static const rentsStore = 'rents';
  static const changesStore = 'rentChanges';
  static const paymentsStore = 'rentPayments';
  static const chartsStore = 'rentCharts';
  static const settingsStore = 'rentSettings';

  /// The key of the settings' one record.
  static const settingsKey = 'settings';

  /// [data]'s records in the Rent stores, keyed and saved exactly as the
  /// database keeps them, for an export. Only what reads back: changes and
  /// payments of the rents that are there, charts of screens that are
  /// there.
  static Map<String, List<BackupRecord>> storesOf(RentData data) {
    final rentIds = {for (final rent in data.rents) rent.id};
    return {
      rentsStore: [
        for (final rent in data.rents) BackupRecord(rent.id!, rent.toJson()),
      ],
      changesStore: [
        for (final change in data.changes)
          if (rentIds.contains(change.rentId))
            BackupRecord(change.id!, change.toJson()),
      ],
      paymentsStore: [
        for (final payment in data.payments)
          if (rentIds.contains(payment.rentId))
            BackupRecord(payment.id!, payment.toJson()),
      ],
      chartsStore: [
        for (final scope in [
          const RentScope.overview(),
          for (final rent in data.rents) RentScope.rent(rent.id!),
        ])
          if (data.charts[scope] case final charts?)
            BackupRecord(scope.key, RentChart.listToJson(charts)),
      ],
      settingsStore: [
        if (data.settings case final settings?)
          BackupRecord(settingsKey, settings.toJson()),
      ],
    };
  }

  /// Without ids, which belong to a device.
  final List<Rent> rents;

  /// By month.
  final List<BackupRentChange> changes;

  /// By date.
  final List<BackupRentPayment> payments;

  /// The overview's charts first, then each rent's, each screen in order.
  final List<BackupRentChart> charts;

  /// Null when the user hadn't picked a currency.
  final RentSettings? settings;
}

/// Why a rent change in a backup is left out.
enum ChangeLeftOut {
  /// Its rent has another change for that month here.
  monthTaken,

  /// Its month isn't after its rent's first month here.
  notAfterFirstMonth,
}

/// What importing a backup would add to this device and what it leaves.
/// Rents, rent changes, payments and charts are matched by uuid, and
/// anything this device doesn't have is added; nothing here is removed or
/// changed. Left out: a change whose rent has another for its month here
/// (or whose month isn't after the rent's first month here); a rent's
/// changes and payments when the rent is in another currency here than in
/// the backup (their amounts are in the backup's); a chart whose screen
/// already shows its kind. The backup's currency is taken only when this
/// device hasn't picked one.
class RentImport {
  const RentImport({
    required this.newRents,
    required this.rentsHere,
    required this.newChanges,
    required this.changesHere,
    required this.changesLeftOut,
    required this.newPayments,
    required this.paymentsHere,
    required this.otherCurrency,
    required this.newCharts,
    required this.chartsHere,
    required this.chartsLeftOut,
    required this.settings,
    required this.localRents,
    required this.backupRents,
  });

  /// Works out what importing [backup] into [here] would do.
  factory RentImport.plan(RentBackup backup, RentData here) {
    final localRents = {for (final rent in here.rents) rent.uuid: rent};
    final backupRents = {for (final rent in backup.rents) rent.uuid: rent};
    final uuidOf = {for (final rent in here.rents) rent.id: rent.uuid};
    bool sameCurrency(String rentUuid) => switch (localRents[rentUuid]) {
      final rent? => rent.currency == backupRents[rentUuid]!.currency,
      null => true,
    };

    final changeIds = {for (final change in here.changes) change.uuid};
    final taken = <(String, YearMonth)>{
      for (final change in here.changes)
        if (uuidOf[change.rentId] case final uuid?) (uuid, change.month),
    };
    final newChanges = <BackupRentChange>[];
    final changesLeftOut = <(BackupRentChange, ChangeLeftOut)>[];
    final otherCurrency = <String, ({int changes, int payments})>{};
    void count(String rentUuid, {int changes = 0, int payments = 0}) {
      final was = otherCurrency[rentUuid] ?? (changes: 0, payments: 0);
      otherCurrency[rentUuid] = (
        changes: was.changes + changes,
        payments: was.payments + payments,
      );
    }

    var changesHere = 0;
    for (final change in backup.changes) {
      final first =
          (localRents[change.rentUuid] ?? backupRents[change.rentUuid]!)
              .firstMonth;
      if (changeIds.contains(change.uuid)) {
        changesHere++;
      } else if (!sameCurrency(change.rentUuid)) {
        count(change.rentUuid, changes: 1);
      } else if (!change.month.isAfter(first)) {
        changesLeftOut.add((change, ChangeLeftOut.notAfterFirstMonth));
      } else if (!taken.add((change.rentUuid, change.month))) {
        changesLeftOut.add((change, ChangeLeftOut.monthTaken));
      } else {
        newChanges.add(change);
      }
    }

    final paymentIds = {for (final payment in here.payments) payment.uuid};
    final newPayments = <BackupRentPayment>[];
    var paymentsHere = 0;
    for (final payment in backup.payments) {
      if (paymentIds.contains(payment.uuid)) {
        paymentsHere++;
      } else if (!sameCurrency(payment.rentUuid)) {
        count(payment.rentUuid, payments: 1);
      } else {
        newPayments.add(payment);
      }
    }

    // Each screen here by its rent's uuid (null: the overview), with the
    // kinds it shows.
    final chartIds = <String>{};
    final kinds = <String?, Set<RentChartKind>>{};
    for (final MapEntry(key: scope, value: charts) in here.charts.entries) {
      final rentId = scope.rentId;
      final place = rentId == null ? null : uuidOf[rentId];
      if (rentId != null && place == null) continue;
      for (final chart in charts) {
        chartIds.add(chart.uuid);
        kinds.putIfAbsent(place, () => {}).add(chart.kind);
      }
    }
    final newCharts = <BackupRentChart>[];
    final chartsLeftOut = <BackupRentChart>[];
    var chartsHere = 0;
    for (final item in backup.charts) {
      if (chartIds.contains(item.chart.uuid)) {
        chartsHere++;
      } else if (kinds
          .putIfAbsent(item.rentUuid, () => {})
          .add(item.chart.kind)) {
        newCharts.add(item);
      } else {
        chartsLeftOut.add(item);
      }
    }

    final newRents = [
      for (final rent in backup.rents)
        if (!localRents.containsKey(rent.uuid)) rent,
    ];
    return RentImport(
      newRents: newRents,
      rentsHere: backup.rents.length - newRents.length,
      newChanges: newChanges,
      changesHere: changesHere,
      changesLeftOut: changesLeftOut,
      newPayments: newPayments,
      paymentsHere: paymentsHere,
      otherCurrency: otherCurrency,
      newCharts: newCharts,
      chartsHere: chartsHere,
      chartsLeftOut: chartsLeftOut,
      settings: here.settings == null ? backup.settings : null,
      localRents: localRents,
      backupRents: backupRents,
    );
  }

  /// Rents this device doesn't have (by uuid), to add.
  final List<Rent> newRents;

  /// The backup's rents this device has already.
  final int rentsHere;
  final List<BackupRentChange> newChanges;
  final int changesHere;

  /// Changes left out, and why.
  final List<(BackupRentChange, ChangeLeftOut)> changesLeftOut;
  final List<BackupRentPayment> newPayments;
  final int paymentsHere;

  /// By rent uuid, the changes and payments left out because the rent is
  /// in another currency here than in the backup.
  final Map<String, ({int changes, int payments})> otherCurrency;

  /// Charts to add at the end of their screens.
  final List<BackupRentChart> newCharts;
  final int chartsHere;

  /// Charts whose screen already shows their kind.
  final List<BackupRentChart> chartsLeftOut;

  /// The currency to take, when this device hasn't picked one.
  final RentSettings? settings;

  /// This device's rents, by uuid.
  final Map<String, Rent> localRents;

  /// The backup's rents, by uuid.
  final Map<String, Rent> backupRents;

  /// The rent [uuid] names, here or in the backup.
  Rent rent(String uuid) => localRents[uuid] ?? backupRents[uuid]!;

  /// Whether there's nothing to add (a currency alone isn't imported).
  bool get isEmpty =>
      newRents.isEmpty &&
      newChanges.isEmpty &&
      newPayments.isEmpty &&
      newCharts.isEmpty;
}

/// What an import added.
typedef ImportedRent = ({int rents, int changes, int payments, int charts});
