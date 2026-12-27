import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/backup_file.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/stocks/chart_spec.dart';
import 'package:just_utilities/src/models/stocks/projection.dart';
import 'package:just_utilities/src/providers/shared/utilities_providers.dart';
import 'package:just_utilities/src/repositories/finances/finances_repository.dart';
import 'package:just_utilities/src/repositories/projects/projects_repository.dart';
import 'package:just_utilities/src/repositories/shared/home_repository.dart';
import 'package:just_utilities/src/repositories/stocks/stocks_repository.dart';
import 'package:just_utilities/src/services/backup/backup_codec.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';
import 'package:just_utilities/src/services/migrations/migrations.dart';
import 'package:just_utilities/src/utils/ids.dart';

import '../support/stocks_seed.dart';

/// Stores' raw records: each store's records by key.
typedef Stores = Map<String, Map<Object, Map<String, Object?>>>;

/// The app's database in [databases], opened as `main()` opens it.
Future<AppDatabase> openApp(MemoryDatabases databases) async {
  final db = await databases.open();
  addTearDown(db.close);
  return db;
}

/// A database saved at version 1, filled by [seed], then opened by this
/// version of the app, which migrates it.
Future<AppDatabase> updated(Future<void> Function(AppDatabase db) seed) async {
  final databases = MemoryDatabases();
  final old = await databases.openAt(1);
  await seed(old);
  await old.close();
  return openApp(databases);
}

Future<List<String>> homeIds(AppDatabase db) async => [
  for (final utility in await HomeRepository(db).load(utilities)) utility.id,
];

/// [stores], saved by version [from] in a database, as this version of the
/// app leaves them once it has opened the database ([names]: the stores to
/// read back).
Future<Stores> onDatabase(
  Stores stores,
  int from, {
  required List<String> names,
}) async {
  final databases = MemoryDatabases();
  final old = await databases.openAt(from);
  for (final MapEntry(key: name, value: records) in stores.entries) {
    for (final MapEntry(:key, :value) in records.entries) {
      await old.put(Collection<Object>(name), key, value);
    }
  }
  await old.close();
  final db = await openApp(databases);
  return {
    for (final name in names)
      if (await db.find(Collection<Object>(name)) case final records
          when records.isNotEmpty)
        name: {for (final record in records) record.key: record.value},
  };
}

/// [stores], saved by version [from] in a backup file, as this version of
/// the app reads them: migrated in memory ([migrateBackupStores]).
Future<Stores> inBackup(Stores stores, int from) async {
  final migrated = await migrateBackupStores({
    for (final MapEntry(key: name, value: records) in stores.entries)
      name: [
        for (final MapEntry(:key, :value) in records.entries)
          BackupRecord(key, value),
      ],
  }, from: from);
  return {
    for (final MapEntry(key: name, value: records) in migrated.entries)
      name: {for (final record in records) record.key: record.value},
  };
}

void main() {
  test('the migrations go up one version at a time; the database and '
      'backups are in the newest one', () {
    expect(
      [for (final migration in migrations) migration.version],
      [for (var i = 0; i < migrations.length; i++) i + 2],
    );
    expect(schemaVersion, migrations.last.version);
    expect(firstBackupVersion, lessThanOrEqualTo(schemaVersion));
  });

  test('a new database runs no migration: it starts in the current format, '
      'with an empty home', () async {
    final db = await openApp(MemoryDatabases());

    expect(db.version, schemaVersion);
    expect(await homeIds(db), isEmpty);
  });

  group('v002 home list', () {
    test('a version 1 database with a stock gets Stocks on home', () async {
      final db = await updated(seedVuaa());

      expect(db.version, schemaVersion);
      final records = await db.find(const Collection<String>('home'));
      expect(
        {for (final r in records) r.key: r.value},
        {
          'stocks': {'order': 0},
        },
      );
      expect(await homeIds(db), ['stocks']);
    });

    test('so does one with only a projection of the overall', () async {
      final db = await updated(
        (db) => StocksRepository(db).saveProjection(
          Projection(
            uuid: newUuid(),
            name: 'Projected 50',
            targetDate: LocalDate.parse('2040-09-01'),
            method: GrowthMethod.holdingTime,
          ),
        ),
      );

      expect(await homeIds(db), ['stocks']);
    });

    test('one without data, or with only charts, starts with an empty '
        'home', () async {
      final empty = await updated((db) async {});
      final chartsOnly = await updated(
        (db) => StocksRepository(db).saveCharts(const ChartScope.overview(), [
          newChart(ChartKind.allocation),
        ]),
      );

      expect(await homeIds(empty), isEmpty);
      expect(await homeIds(chartsOnly), isEmpty);
    });

    test("a backup's stores change as the database's do", () async {
      final stores = <String, Map<Object, Map<String, Object?>>>{
        'stocks': {
          1: {
            'symbol': 'VUAA.DE',
            'name': 'Vanguard',
            'exchange': 'XETRA',
            'currency': 'EUR',
          },
        },
      };

      final backup = await inBackup(stores, 1);
      expect(backup['home'], {
        'stocks': {'order': 0},
      });
      expect(
        backup,
        await onDatabase(stores, 1, names: ['home', 'stocks', 'projections']),
      );
    });
  });

  group('v003 other savings', () {
    const balances = Collection<int>('balances');
    const salaries = Collection<int>('salaries');

    // As version 2 saved them: balances without other savings.
    Stores version2() => {
      'balances': {
        1: {
          'uuid': 'b1',
          'month': '2026-10',
          'amount': 454000,
          'currency': 'SEK',
          'oneOff': false,
          'note': '',
        },
        2: {
          'uuid': 'b2',
          'month': '2026-11',
          'amount': 40000,
          'currency': 'EUR',
          'oneOff': true,
          'note': 'Bought a car',
        },
      },
      'salaries': {
        1: {
          'uuid': 's1',
          'month': '2026-11',
          'net': 32000,
          'gross': 44000,
          'currency': 'SEK',
        },
      },
    };

    test("a version 2 database's balances get other savings of 0, and read "
        'back', () async {
      final databases = MemoryDatabases();
      final old = await databases.openAt(2);
      for (final MapEntry(:key, :value) in version2()['balances']!.entries) {
        await old.put(balances, key as int, value);
      }
      for (final MapEntry(:key, :value) in version2()['salaries']!.entries) {
        await old.put(salaries, key as int, value);
      }
      await old.close();

      final db = await openApp(databases);

      expect(db.version, schemaVersion);
      expect(
        [for (final r in await db.find(balances)) r.value],
        [
          {...version2()['balances']![1]!, 'otherSavings': 0},
          {...version2()['balances']![2]!, 'otherSavings': 0},
        ],
      );
      // Nothing else changes.
      expect(
        [for (final r in await db.find(salaries)) r.value],
        [version2()['salaries']![1]],
      );

      final read = await FinancesRepository(db).watchBalances().first;
      expect([for (final b in read) b.otherSavings], [0, 0]);
      expect([for (final b in read) b.note], ['', 'Bought a car']);
    });

    test("a backup's stores change as the database's do", () async {
      final backup = await inBackup(version2(), 2);

      expect(backup['balances']![2], {
        ...version2()['balances']![2]!,
        'otherSavings': 0,
      });
      expect(backup['salaries'], version2()['salaries']);
      expect(
        backup,
        await onDatabase(version2(), 2, names: ['balances', 'salaries']),
      );
    });

    test('a version 1 database, which had no balances, opens too', () async {
      final db = await updated((db) async {});

      expect(db.version, schemaVersion);
      expect(await db.find(balances), isEmpty);
    });
  });

  group('v004 payment projects', () {
    const payments = Collection<int>('payments');

    Map<String, Object?> project(
      String name,
      String start, {
      num? rate,
      num? fixedPrice,
    }) => {
      'uuid': name,
      'companyId': 1,
      'name': name,
      'start': start,
      'rate': rate,
      'fixedPrice': fixedPrice,
    };
    Map<String, Object?> hours(int projectId, num hours) => {
      'uuid': 'h$projectId$hours',
      'projectId': projectId,
      'date': '2026-06-02',
      'hours': hours,
      'task': 'Work',
    };
    Map<String, Object?> payment(
      String date,
      num amount, {
      int companyId = 1,
      Map<int, num>? parts,
    }) => {
      'uuid': '$date $amount',
      'companyId': companyId,
      'date': date,
      'amount': amount,
      if (parts != null)
        'projects': [
          for (final MapEntry(key: id, value: amount) in parts.entries)
            {'projectId': id, 'amount': amount},
        ],
    };
    // As version 3 saved them: payments without projects.
    Stores version3() => {
      'companies': {
        1: {'uuid': 'c1', 'name': 'Acme', 'currency': 'EUR'},
        2: {'uuid': 'c2', 'name': 'Nordic AB', 'currency': 'SEK'},
      },
      'projects': {
        1: project('Website', '2026-01-10', fixedPrice: 4000),
        2: project('App', '2026-02-01', rate: 60),
        3: project('Support', '2026-06-01', rate: 40),
        // Added last, but it started first.
        4: project('Logo', '2025-12-01', fixedPrice: 500),
      },
      'hours': {1: hours(2, 7.5), 2: hours(2, 2.5), 3: hours(3, 2)},
      'payments': {
        1: payment('2026-08-15', 1500),
        4: payment('2026-03-01', 3000),
        5: payment('2026-11-10', 1000),
        6: payment('2026-11-10', 50),
        7: payment('2026-10-01', 900, companyId: 2),
      },
      // Rent's payments, a store of their own, have no projects.
      'rentPayments': {
        1: {
          'uuid': 'r1',
          'rentId': 1,
          'date': '2026-09-01',
          'amount': 9000,
          'currency': 'SEK',
          'converted': null,
          'rate': null,
          'rateDate': null,
        },
      },
    };
    // By date, each to the projects by start: Logo costs €500, Website
    // €4,000, App €600 and Support €80.
    final connected = {
      1: payment('2026-08-15', 1500, parts: {1: 1500}),
      4: payment('2026-03-01', 3000, parts: {4: 500, 1: 2500}),
      // €320 more than everything owed stays on the last one it reaches.
      5: payment('2026-11-10', 1000, parts: {2: 600, 3: 400}),
      // Nothing is owed by then: it's the newest's.
      6: payment('2026-11-10', 50, parts: {3: 50}),
      // Its company has no project yet.
      7: payment('2026-10-01', 900, companyId: 2, parts: {}),
    };
    final others = ['companies', 'hours', 'rentPayments'];

    test("a version 3 database's payments are connected to the oldest projects "
        'that owe, the oldest payment first; they read back', () async {
      final databases = MemoryDatabases();
      final old = await databases.openAt(3);
      for (final MapEntry(key: name, value: records) in version3().entries) {
        for (final MapEntry(:key, :value) in records.entries) {
          await old.put(Collection<Object>(name), key, value);
        }
      }
      await old.close();
      final db = await openApp(databases);
      expect(db.version, schemaVersion);

      final migrated = {
        for (final r in await db.find(payments)) r.key: r.value,
      };
      expect(migrated, connected);
      for (final name in others) {
        expect({
          for (final r in await db.find(Collection<Object>(name)))
            r.key: r.value,
        }, version3()[name]);
      }

      final read = await ProjectsRepository(db).watchPayments().first;
      expect(
        [for (final p in read) (p.id, p.amount, p.waiting)],
        [(4, 3000, 0), (1, 1500, 0), (7, 900, 900), (5, 1000, 0), (6, 50, 0)],
      );
    });

    test("a backup's stores change as the database's do", () async {
      final backup = await inBackup(version3(), 3);
      expect(backup['payments'], connected);
      expect(
        backup,
        await onDatabase(version3(), 3, names: version3().keys.toList()),
      );
    });

    test('prices and parts are to the cent', () async {
      final stores = <String, Map<Object, Map<String, Object?>>>{
        'companies': {
          1: {'uuid': 'c1', 'name': 'Acme', 'currency': 'EUR'},
        },
        'projects': {
          // 1.25 h are €59.375; 0.7 h €7.07 (7.069999999999999 in doubles).
          1: project('Consulting', '2026-03-01', rate: 47.5),
          2: project('Support', '2026-06-01', rate: 10.1),
        },
        'hours': {1: hours(1, 1.25), 2: hours(2, 0.7)},
        'payments': {
          1: payment('2026-08-15', 0.1),
          2: payment('2026-08-16', 0.2),
          3: payment('2026-08-17', 66.15),
        },
      };
      expect((await inBackup(stores, 3))['payments'], {
        1: payment('2026-08-15', 0.1, parts: {1: 0.1}),
        2: payment('2026-08-16', 0.2, parts: {1: 0.2}),
        3: payment('2026-08-17', 66.15, parts: {1: 59.08, 2: 7.07}),
      });
    });

    test('a database from before Projects opens too', () async {
      final db = await updated((db) async {});
      expect(await db.find(payments), isEmpty);
    });
  });

  group('v005 archived projects', () {
    // As version 4 saved them: projects without the day they were archived,
    // and payments that could still be without a project.
    Stores version4() => {
      'companies': {
        1: {'uuid': 'c1', 'name': 'Acme', 'currency': 'EUR'},
      },
      'projects': {
        1: {
          'uuid': 'p1',
          'companyId': 1,
          'name': 'Website',
          'start': '2026-01-10',
          'rate': null,
          'fixedPrice': 4000,
        },
        2: {
          'uuid': 'p2',
          'companyId': 1,
          'name': 'App',
          'start': '2026-02-01',
          'rate': 60,
          'fixedPrice': null,
        },
      },
      'hours': {
        1: {
          'uuid': 'h1',
          'projectId': 2,
          'date': '2026-02-03',
          'hours': 10,
          'task': 'Work',
        },
      },
      'payments': {
        1: {
          'uuid': 'm1',
          'companyId': 1,
          'date': '2026-03-01',
          'amount': 3000,
          'projects': <Object?>[],
        },
        2: {
          'uuid': 'm2',
          'companyId': 1,
          'date': '2026-08-15',
          'amount': 1000,
          'projects': [
            {'projectId': 2, 'amount': 400},
          ],
        },
        3: {
          'uuid': 'm3',
          'companyId': 1,
          'date': '2026-09-01',
          'amount': 100,
          'projects': [
            {'projectId': 1, 'amount': 100},
          ],
        },
      },
    };
    Stores version5() => {
      ...version4(),
      'projects': {
        for (final MapEntry(:key, :value) in version4()['projects']!.entries)
          key: {...value, 'archived': null},
      },
      // The oldest that owes gets what had no project: Website had €3,900
      // left.
      'payments': {
        1: {
          ...version4()['payments']![1]!,
          'projects': [
            {'projectId': 1, 'amount': 3000},
          ],
        },
        2: {
          ...version4()['payments']![2]!,
          'projects': [
            {'projectId': 2, 'amount': 400},
            {'projectId': 1, 'amount': 600},
          ],
        },
        3: version4()['payments']![3]!,
      },
    };
    final names = version4().keys.toList();

    test("a version 4 database's projects are open, and its payments all "
        'connected; they read back', () async {
      expect(await onDatabase(version4(), 4, names: names), version5());

      final databases = MemoryDatabases();
      final old = await databases.openAt(4);
      for (final MapEntry(:key, :value) in version4()['projects']!.entries) {
        await old.put(const Collection<int>('projects'), key as int, value);
      }
      await old.close();
      final db = await openApp(databases);
      final read = await ProjectsRepository(db).watchProjects().first;
      expect(
        [for (final p in read) (p.name, p.archived)],
        [('Website', null), ('App', null)],
      );
    });

    test("a backup's stores change as the database's do", () async {
      expect(await inBackup(version4(), 4), version5());
    });
  });

  test("a backup's stores in memory are read and written as the database's "
      'are', () async {
    const stocks = Collection<int>('stocks');
    const home = Collection<String>('home');
    final original = {'symbol': 'B', 'n': 2};
    final memory = MemoryStores({
      'stocks': {
        5: original,
        3: {'symbol': 'A', 'n': 2},
      },
    });

    // Key order, sorted by fields, picked by a field.
    expect([for (final r in await memory.find(stocks)) r.key], [3, 5]);
    expect(
      [
        for (final r in await memory.find(
          stocks,
          const DataQuery(sortBy: ['symbol']),
        ))
          r.value['symbol'],
      ],
      ['A', 'B'],
    );
    expect(
      [
        for (final r in await memory.find(
          stocks,
          const DataQuery(where: ('symbol', 'B')),
        ))
          r.key,
      ],
      [5],
    );
    // New int keys count up from the largest.
    expect(await memory.add(stocks, {'symbol': 'C'}), 6);
    await memory.put(home, 'stocks', {'order': 0});
    expect(await memory.get(home, 'stocks'), {'order': 0});
    await memory.delete(stocks, 3);
    await memory.deleteWhere(stocks, const DataQuery(where: ('symbol', 'C')));
    expect(memory.stores, {
      'stocks': {5: original},
      'home': {
        'stocks': {'order': 0},
      },
    });
    // What it holds is its own copy.
    (await memory.get(stocks, 5))!['symbol'] = 'changed';
    original['symbol'] = 'changed';
    expect((await memory.get(stocks, 5))!['symbol'], 'B');
  });
}
