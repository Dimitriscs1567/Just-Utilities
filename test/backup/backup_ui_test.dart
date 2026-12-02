import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/stocks/chart_spec.dart';
import 'package:just_utilities/src/models/stocks/projection.dart';
import 'package:just_utilities/src/providers/shared/utilities_providers.dart';
import 'package:just_utilities/src/repositories/shared/home_repository.dart';
import 'package:just_utilities/src/repositories/stocks/stocks_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/migrations/migrations.dart';
import 'package:just_utilities/src/utils/ids.dart';
import 'package:material_ui/material_ui.dart';

import '../support/backup_seed.dart';
import '../support/fake_backup_files.dart';
import '../support/fake_yahoo.dart';
import '../support/sheet_data.dart';
import '../support/stocks_seed.dart';
import '../support/test_app.dart';

final yahoo = FakeYahoo(prices: {'VUAA.DE': 129.28});

/// VUAA with the sheet's first 16 purchases, and value vs invested on the
/// overview.
Future<void> seedSixteen(AppDatabase db) async {
  await seedVuaa(purchases: false)(db);
  final repository = StocksRepository(db);
  for (final purchase in sheetPurchases(1).take(16)) {
    await repository.addPurchase(purchase);
  }
  await repository.saveCharts(const ChartScope.overview(), [
    newChart(ChartKind.valueVsInvested),
  ]);
}

/// A backup from another device: VUAA with all 18 purchases, a projection,
/// and two charts on the overview. In a widget test, inside `runAsync`.
Future<Uint8List> otherDevice() => backupFrom((db) async {
  final repository = StocksRepository(db);
  final stock = await repository.addStock(vuaa);
  for (final purchase in sheetPurchases(stock.id!)) {
    await repository.addPurchase(purchase);
  }
  await repository.saveCharts(const ChartScope.overview(), [
    newChart(ChartKind.valueVsInvested),
    newChart(ChartKind.allocation),
  ]);
  await repository.saveProjection(
    Projection(
      uuid: newUuid(),
      name: 'Projected 50 · 8%',
      targetDate: LocalDate.parse('2040-09-01'),
      method: GrowthMethod.fixedRate,
      fixedRate: 0.08,
    ),
  );
});

Future<void> tapImport(WidgetTester tester) async {
  await tester.tap(find.text('Import backup'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Settings says what a backup holds and exports it in the '
      'current version', (tester) async {
    final files = FakeBackupFiles();
    await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: (db) async {
        await seedVuaa()(db);
        await StocksRepository(db).saveCharts(const ChartScope.overview(), [
          newChart(ChartKind.valueVsInvested),
        ]);
      },
      backupFiles: files,
      location: '/settings',
    );
    expect(find.text('Backup'), findsOneWidget);
    expect(find.text('1 stock, 18 purchases, 1 chart'), findsOneWidget);

    await tester.tap(find.text('Export backup'));
    await tester.pumpAndSettle();

    final (name, bytes) = files.exported.single;
    expect(name, 'just_utilities_backup_2026-11-28.json');
    final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    expect(json['version'], schemaVersion);
    final stores = json['stores']! as Map<String, Object?>;
    expect(stores.keys, [
      'stocks',
      'purchases',
      'charts',
      'projections',
      'balances',
      'salaries',
      'financesCharts',
      'financesSettings',
      'companies',
      'projects',
      'hours',
      'payments',
      'projectsCharts',
      'projectsSettings',
      'rents',
      'rentChanges',
      'rentPayments',
      'rentCharts',
      'rentSettings',
      'cars',
      'carKm',
      'carTyres',
      'carFittings',
      'carsCharts',
      'carsSettings',
    ]);
    expect(stores['purchases'], hasLength(18));
    expect((stores['purchases']! as List<Object?>).first, {
      'key': 1,
      'value': {
        'uuid': sheetUuid(1, 0),
        'stockId': 1,
        'date': '2025-06-30',
        'amount': 100.0,
        'shares': 0.98775187,
      },
    });
  });

  testWidgets('an import says what it adds, then adds it', (tester) async {
    final app = await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedSixteen,
      backupFiles: FakeBackupFiles(
        toPick: (await tester.runAsync(otherDevice))!,
      ),
      location: '/settings',
      tall: true,
    );

    await tapImport(tester);
    expect(find.text('Import this backup?'), findsOneWidget);
    expect(find.text('Made on 28 Nov 2026.'), findsOneWidget);
    expect(find.text('•  2 purchases of VUAA'), findsOneWidget);
    expect(find.text('•  1 projection: Projected 50 · 8%'), findsOneWidget);
    expect(find.text('•  1 chart: Allocation on the overview'), findsOneWidget);
    expect(
      find.text('Already here, left as they are: VUAA and 16 purchases.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Left out: Value vs invested, which the overview already shows.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Nothing on this device is removed or changed.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(
      find.text('Imported 2 purchases, 1 projection and 1 chart'),
      findsOneWidget,
    );
    expect(
      find.text('1 stock, 18 purchases, 1 projection, 2 charts'),
      findsOneWidget,
    );
    final data = (await tester.runAsync(
      () => StocksRepository(app.database).data(),
    ))!;
    expect(data.purchases, hasLength(18));
    expect(data.projections.single.name, 'Projected 50 · 8%');
  });

  testWidgets('an import puts on home a utility it adds to', (tester) async {
    final app = await pumpApp(
      tester,
      home: null,
      yahoo: yahoo.client,
      backupFiles: FakeBackupFiles(
        toPick: (await tester.runAsync(otherDevice))!,
      ),
      location: '/settings',
    );
    Future<List<String>> homeIds() async => [
      for (final utility in (await tester.runAsync(
        () => HomeRepository(app.database).load(utilities),
      ))!)
        utility.id,
    ];
    expect(await homeIds(), isEmpty);

    await tapImport(tester);
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(
      find.text('Imported 1 stock, 18 purchases, 1 projection and 2 charts'),
      findsOneWidget,
    );
    expect(await homeIds(), ['stocks']);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Stocks'), findsOneWidget);
  });

  testWidgets('an import can be cancelled, and adds nothing then', (
    tester,
  ) async {
    final app = await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedSixteen,
      backupFiles: FakeBackupFiles(
        toPick: (await tester.runAsync(otherDevice))!,
      ),
      location: '/settings',
    );

    await tapImport(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Import this backup?'), findsNothing);
    final data = (await tester.runAsync(
      () => StocksRepository(app.database).data(),
    ))!;
    expect(data.purchases, hasLength(16));
    expect(data.projections, isEmpty);
  });

  testWidgets("a device's own backup has nothing to import", (tester) async {
    final files = FakeBackupFiles();
    await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedVuaa(),
      backupFiles: files,
      location: '/settings',
    );
    await tester.tap(find.text('Export backup'));
    await tester.pumpAndSettle();
    files.toPick = files.exported.single.$2;

    await tapImport(tester);

    expect(find.text('Nothing to import'), findsOneWidget);
    expect(
      find.text('This device already has everything in this backup.'),
      findsOneWidget,
    );
  });

  testWidgets('a file that is not a backup, or is from a newer or an older '
      'version, is refused', (tester) async {
    final files = FakeBackupFiles(toPick: utf8.encode('hello'));
    await pumpApp(tester, backupFiles: files, location: '/settings');

    await tapImport(tester);
    expect(find.text("Can't import this file"), findsOneWidget);
    expect(
      find.text("It isn't a Just Utilities backup, or it's damaged."),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    files.toPick = utf8.encode(
      jsonEncode({'app': 'just_utilities', 'version': schemaVersion + 1}),
    );
    await tapImport(tester);
    expect(
      find.text(
        "It's from a newer version of Just Utilities (backup version "
        '${schemaVersion + 1}). Update the app, then import it again.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    // A file of the first format, laid out per utility.
    files.toPick = utf8.encode(
      jsonEncode({
        'app': 'just_utilities',
        'version': 1,
        'stocks': {'stocks': <Object?>[]},
      }),
    );
    await tapImport(tester);
    expect(find.text("Can't import this file"), findsOneWidget);
    expect(
      find.text(
        "It's from an older version of Just Utilities (backup version 1), "
        "which this version can't import. Make a new backup with an "
        'up-to-date Just Utilities and import that.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a cancelled file picker does nothing', (tester) async {
    await pumpApp(
      tester,
      backupFiles: FakeBackupFiles(),
      location: '/settings',
    );

    await tapImport(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });
}
