import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/finances/balance.dart';
import 'package:just_utilities/src/models/finances/finance_chart.dart';
import 'package:just_utilities/src/models/finances/finances_backup.dart';
import 'package:just_utilities/src/models/finances/finances_settings.dart';
import 'package:just_utilities/src/models/shared/backup_file.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/repositories/finances/finances_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';
import 'package:just_utilities/src/services/migrations/migrations.dart';

import '../support/finances_seed.dart';

/// A device's own in-memory database.
Future<AppDatabase> openDevice() async {
  final db = await MemoryDatabases().open('device.db');
  addTearDown(db.close);
  return db;
}

/// A device: [db], or a new one.
Future<FinancesRepository> device([AppDatabase? db]) async =>
    FinancesRepository(db ?? await openDevice());

/// The laptop: the sample balances and salaries, SEK for the totals, and
/// savings per month and balance over time on the Savings tab.
Future<FinancesRepository> laptop([AppDatabase? db]) async {
  final laptop = await device(db);
  for (final item in sampleBalances()) {
    await laptop.saveBalance(item);
  }
  for (final item in sampleSalaries()) {
    await laptop.saveSalary(item);
  }
  await laptop.saveCharts(FinancesTab.savings, [
    newFinanceChart(FinanceChartKind.savingsPerMonth),
    newFinanceChart(FinanceChartKind.balanceOverTime),
  ]);
  await laptop.saveSettings(
    const FinancesSettings(currency: FinanceCurrency.sek),
  );
  return laptop;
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

/// What [from]'s backup holds for Finances, read back as an import reads
/// it.
Future<FinancesBackup> backupOf(FinancesRepository from) async =>
    FinancesBackup.fromStores(
      throughJson(FinancesBackup.storesOf(await from.data())),
    );

Future<FinancesImport> plan(
  FinancesRepository from,
  FinancesRepository into,
) async => FinancesImport.plan(await backupOf(from), await into.data());

/// Stores with one balance changed by [change], to check what's refused.
Map<String, List<BackupRecord>> storesWith(
  void Function(Map<String, Object?>) change,
) {
  final balance = <String, Object?>{
    'uuid': 'b1',
    'month': '2026-10',
    'amount': 454000,
    'currency': 'SEK',
    'otherSavings': 0,
    'oneOff': false,
    'note': '',
  };
  change(balance);
  return {
    FinancesBackup.balancesStore: [BackupRecord(1, balance)],
  };
}

void main() {
  test('an export holds the Finances stores record for record, as the '
      'database keeps them', () async {
    final db = await openDevice();
    final stores = FinancesBackup.storesOf(await (await laptop(db)).data());

    for (final name in [
      FinancesBackup.balancesStore,
      FinancesBackup.salariesStore,
      FinancesBackup.chartsStore,
      FinancesBackup.settingsStore,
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
    expect(stores[FinancesBackup.balancesStore], hasLength(6));
    expect(stores[FinancesBackup.settingsStore]!.single.toJson(), {
      'key': 'settings',
      'value': {'currency': 'SEK'},
    });
  });

  test('an empty device gets everything, and only once', () async {
    final from = await laptop();
    final into = await device();

    final first = await plan(from, into);
    expect(first.newBalances, hasLength(6));
    expect(first.newSalaries, hasLength(6));
    expect(first.newCharts, hasLength(2));
    expect(
      first.settings,
      const FinancesSettings(currency: FinanceCurrency.sek),
    );
    expect(await into.importBackup(first), (
      balances: 6,
      salaries: 6,
      charts: 2,
    ));

    final here = await into.data();
    final there = await from.data();
    expect(
      [for (final b in here.balances) (b.uuid, b.month, b.amount, b.oneOff)],
      [for (final b in there.balances) (b.uuid, b.month, b.amount, b.oneOff)],
    );
    expect(here.balances[3].note, 'Bought a car');
    expect(here.charts[FinancesTab.savings], there.charts[FinancesTab.savings]);
    expect(here.settings, there.settings);

    final second = await plan(from, into);
    expect(second.isEmpty, isTrue);
    expect(second.balancesHere, 6);
    expect(second.salariesHere, 6);
    expect(second.chartsHere, 2);
    // The same plan applied twice adds nothing the second time.
    expect(await into.importBackup(first), (
      balances: 0,
      salaries: 0,
      charts: 0,
    ));
  });

  test('a month this device has already keeps its own balance', () async {
    final from = await laptop();
    final into = await device();
    final mine = await into.saveBalance(balance('2026-05', 71000));
    await into.saveCharts(FinancesTab.savings, [
      newFinanceChart(FinanceChartKind.savingsPerMonth),
    ]);
    await into.saveSettings(
      const FinancesSettings(currency: FinanceCurrency.eur),
    );

    final import = await plan(from, into);
    expect(
      [for (final b in import.balancesLeftOut) b.month.toString()],
      ['2026-05'],
    );
    expect(import.newBalances, hasLength(5));
    expect(
      [for (final c in import.chartsLeftOut) c.kind],
      [FinanceChartKind.savingsPerMonth],
    );
    expect(
      [for (final c in import.newCharts) c.kind],
      [FinanceChartKind.balanceOverTime],
    );
    expect(import.settings, isNull);

    await into.importBackup(import);
    final here = await into.data();
    expect(here.balances.where((b) => b.month == mine.month), [mine]);
    expect(
      [for (final c in here.charts[FinancesTab.savings]!) c.kind],
      [FinanceChartKind.savingsPerMonth, FinanceChartKind.balanceOverTime],
    );
    expect(
      here.settings,
      const FinancesSettings(currency: FinanceCurrency.eur),
    );
  });

  test('other savings travel with their balance', () async {
    final from = await device();
    await from.saveBalance(balance('2026-04', 50000, otherSavings: 3000));
    final into = await device();

    final backup = await backupOf(from);
    expect(backup.balances.single.otherSavings, 3000);
    await into.importBackup(await plan(from, into));

    final here = await into.data();
    expect([for (final b in here.balances) b.otherSavings], [3000]);
  });

  test('a uuid or a month that comes twice is taken once', () {
    final backup = FinancesBackup.fromStores({
      FinancesBackup.balancesStore: [
        for (final (key, (uuid, month)) in [
          ('a', '2026-01'),
          ('a', '2026-02'),
          ('b', '2026-01'),
          ('c', '2026-03'),
        ].indexed)
          BackupRecord(key + 1, {
            'uuid': uuid,
            'month': month,
            'amount': 1,
            'currency': 'EUR',
            'otherSavings': 0,
            'oneOff': false,
            'note': '',
          }),
      ],
    });
    expect([for (final b in backup.balances) b.uuid], ['a', 'c']);
    expect(backup.salaries, isEmpty);
    expect(backup.charts, isEmpty);
    expect(backup.settings, isNull);
  });

  test('anything the database would not keep makes the stores damaged', () {
    final broken = <String, Map<String, List<BackupRecord>>>{
      'negative amount': storesWith((b) => b['amount'] = -1),
      'negative other savings': storesWith((b) => b['otherSavings'] = -1),
      'no other savings': storesWith((b) => b.remove('otherSavings')),
      'unknown currency': storesWith((b) => b['currency'] = 'USD'),
      'bad month': storesWith((b) => b['month'] = '2026-13'),
      'no note': storesWith((b) => b.remove('note')),
      'one-off not a bool': storesWith((b) => b['oneOff'] = 'yes'),
      'a balance keyed by a name': {
        FinancesBackup.balancesStore: [
          BackupRecord(
            'b1',
            storesWith((_) {})[FinancesBackup.balancesStore]!.single.value,
          ),
        ],
      },
      'net above gross': {
        FinancesBackup.salariesStore: [
          const BackupRecord(1, {
            'uuid': 's',
            'month': '2026-10',
            'net': 50000,
            'gross': 40000,
            'currency': 'SEK',
          }),
        ],
      },
      'unknown chart kind': {
        FinancesBackup.chartsStore: [
          const BackupRecord('savings', {
            'charts': [
              {'uuid': 'c', 'kind': 'bonusOverTime', 'period': 'all'},
            ],
          }),
        ],
      },
      'a chart on the other tab': {
        FinancesBackup.chartsStore: [
          const BackupRecord('salary', {
            'charts': [
              {'uuid': 'c', 'kind': 'savingsPerMonth', 'period': 'all'},
            ],
          }),
        ],
      },
      'charts of no tab': {
        FinancesBackup.chartsStore: [
          const BackupRecord('bonus', {'charts': <Object?>[]}),
        ],
      },
      'unknown currency to show': {
        FinancesBackup.settingsStore: [
          const BackupRecord('settings', {'currency': 'NOK'}),
        ],
      },
      'settings under another key': {
        FinancesBackup.settingsStore: [
          const BackupRecord('other', {'currency': 'SEK'}),
        ],
      },
    };
    for (final MapEntry(key: name, value: stores) in broken.entries) {
      expect(
        () => FinancesBackup.fromStores(stores),
        throwsA(isA<BackupException>()),
        reason: name,
      );
    }
    expect(FinancesBackup.fromStores(storesWith((_) {})).balances, [
      isA<Balance>(),
    ]);
    final empty = FinancesBackup.fromStores(const {});
    expect(empty.balances, isEmpty);
    expect(empty.settings, isNull);
  });
}
