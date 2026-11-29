import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/chart_spec.dart';
import 'package:just_utilities/src/models/local_date.dart';
import 'package:just_utilities/src/models/projection.dart';
import 'package:just_utilities/src/providers/utilities_providers.dart';
import 'package:just_utilities/src/repositories/home_repository.dart';
import 'package:just_utilities/src/repositories/stocks_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';
import 'package:just_utilities/src/services/database/migrations/migrations.dart';
import 'package:just_utilities/src/utils/ids.dart';

import '../../support/stocks_seed.dart';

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
    final db = await openApp(MemoryDatabases());

    expect(db.version, databaseVersion);
    expect(await homeIds(db), isEmpty);
  });

  group('v002 home list', () {
    test('a version 1 database with a stock gets Stocks on home', () async {
      final db = await updated(seedVuaa());

      expect(db.version, 2);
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
  });
}
