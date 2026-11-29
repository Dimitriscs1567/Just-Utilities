import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/core/database/app_database.dart';
import 'package:just_utilities/src/core/database/migrations/migrations.dart';
import 'package:just_utilities/src/core/ids.dart';
import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/utilities/home_repository.dart';
import 'package:just_utilities/src/utilities/stocks/data/stocks_repository.dart';
import 'package:just_utilities/src/utilities/stocks/domain/chart_spec.dart';
import 'package:just_utilities/src/utilities/stocks/domain/projection.dart';
import 'package:just_utilities/src/utilities/utility.dart';
import 'package:sembast/sembast_memory.dart';

import '../../support/stocks_seed.dart';

/// The app's database in [factory], opened as `main()` opens it.
Future<Database> openApp(DatabaseFactory factory) async {
  final db = await factory.openDatabase(
    'test.db',
    version: databaseVersion,
    onVersionChanged: migrateDatabase,
  );
  addTearDown(db.close);
  return db;
}

/// A database saved at version 1 in [factory], filled by [seed], then
/// opened by this version of the app, which migrates it.
Future<Database> updated(
  Future<void> Function(Database db) seed, {
  DatabaseFactory? factory,
}) async {
  final opener = factory ?? newDatabaseFactoryMemory();
  final old = await opener.openDatabase('test.db', version: 1);
  await seed(old);
  await old.close();
  return openApp(opener);
}

Future<List<String>> homeIds(Database db) async => [
  for (final utility in await HomeRepository(db).load(utilities)) utility.id,
];

void main() {
  test('the migrations go up one version at a time, and the database saves '
      'the newest one', () {
    expect(
      [for (final migration in databaseMigrations) migration.version],
      [for (var i = 0; i < databaseMigrations.length; i++) i + 2],
    );
    expect(databaseVersion, databaseMigrations.last.version);
  });

  test('a new database runs no migration: it starts in the current format, '
      'with an empty home', () async {
    final db = await openApp(newDatabaseFactoryMemory());

    expect(db.version, databaseVersion);
    expect(await homeIds(db), isEmpty);
  });

  group('v002 home list', () {
    test('a version 1 database with a stock gets Stocks on home', () async {
      final db = await updated(seedVuaa());

      expect(db.version, 2);
      expect(await stringMapStoreFactory.store('home').find(db), [
        isA<RecordSnapshot<String, Map<String, Object?>>>()
            .having((r) => r.key, 'key', 'stocks')
            .having((r) => r.value, 'value', {'order': 0}),
      ]);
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
  });
}
