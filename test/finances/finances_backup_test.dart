import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/backup_file.dart';
import 'package:just_utilities/src/models/balance.dart';
import 'package:just_utilities/src/models/finance_chart.dart';
import 'package:just_utilities/src/models/finance_currency.dart';
import 'package:just_utilities/src/models/finances_backup.dart';
import 'package:just_utilities/src/models/finances_settings.dart';
import 'package:just_utilities/src/repositories/finances_repository.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';

import '../support/finances_seed.dart';

/// A device: its own in-memory database.
Future<FinancesRepository> device() async {
  final db = await MemoryDatabases().open('device.db');
  addTearDown(db.close);
  return FinancesRepository(db);
}

/// The laptop: the sample balances and salaries, SEK for the totals, and
/// savings per month and balance over time on the Savings tab.
Future<FinancesRepository> laptop() async {
  final laptop = await device();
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

/// [from]'s backup part, through JSON as in a file.
Future<FinancesBackup> backupOf(FinancesRepository from) async =>
    FinancesBackup.fromJson(
      jsonDecode(jsonEncode(FinancesBackup.of(await from.data()).toJson())),
    );

Future<FinancesImport> plan(
  FinancesRepository from,
  FinancesRepository into,
) async => FinancesImport.plan(await backupOf(from), await into.data());

/// A part with one balance changed by [change], to check what's refused.
Map<String, Object?> partWith(void Function(Map<String, Object?>) change) {
  final balance = <String, Object?>{
    'uuid': 'b1',
    'month': '2026-10',
    'amount': 454000,
    'currency': 'SEK',
    'oneOff': false,
    'note': '',
  };
  change(balance);
  return {
    'balances': [balance],
  };
}

void main() {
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

  test('a uuid or a month that comes twice is taken once', () {
    final backup = FinancesBackup.fromJson({
      'balances': [
        for (final (uuid, month) in [
          ('a', '2026-01'),
          ('a', '2026-02'),
          ('b', '2026-01'),
          ('c', '2026-03'),
        ])
          {
            'uuid': uuid,
            'month': month,
            'amount': 1,
            'currency': 'EUR',
            'oneOff': false,
            'note': '',
          },
      ],
    });
    expect([for (final b in backup.balances) b.uuid], ['a', 'c']);
    expect(backup.salaries, isEmpty);
    expect(backup.charts, isEmpty);
    expect(backup.settings, isNull);
  });

  test('anything the app would not write makes the part damaged', () {
    final broken = <String, Map<String, Object?>>{
      'negative amount': partWith((b) => b['amount'] = -1),
      'unknown currency': partWith((b) => b['currency'] = 'USD'),
      'bad month': partWith((b) => b['month'] = '2026-13'),
      'no note': partWith((b) => b.remove('note')),
      'one-off not a bool': partWith((b) => b['oneOff'] = 'yes'),
      'net above gross': {
        'salaries': [
          {
            'uuid': 's',
            'month': '2026-10',
            'net': 50000,
            'gross': 40000,
            'currency': 'SEK',
          },
        ],
      },
      'unknown chart kind': {
        'charts': [
          {'uuid': 'c', 'kind': 'bonusOverTime', 'period': 'all'},
        ],
      },
      'unknown currency to show': {
        'settings': {'currency': 'NOK'},
      },
    };
    for (final MapEntry(key: name, value: part) in broken.entries) {
      expect(
        () => FinancesBackup.fromJson(part),
        throwsA(isA<BackupException>()),
        reason: name,
      );
    }
    expect(FinancesBackup.fromJson(partWith((_) {})).balances, [
      isA<Balance>(),
    ]);
  });
}
