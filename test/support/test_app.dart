import 'dart:ui' show Size;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_utilities/src/app.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/shared/utility.dart';
import 'package:just_utilities/src/providers/shared/backup_providers.dart';
import 'package:just_utilities/src/providers/shared/database_provider.dart';
import 'package:just_utilities/src/providers/shared/exchange_rates_providers.dart';
import 'package:just_utilities/src/providers/shared/formats_providers.dart';
import 'package:just_utilities/src/providers/shared/preferences_providers.dart';
import 'package:just_utilities/src/providers/shared/router_provider.dart';
import 'package:just_utilities/src/providers/shared/today_providers.dart';
import 'package:just_utilities/src/providers/shared/utilities_providers.dart'
    as app_utilities
    show utilities;
import 'package:just_utilities/src/providers/shared/utilities_providers.dart';
import 'package:just_utilities/src/providers/stocks/stocks_providers.dart';
import 'package:just_utilities/src/repositories/shared/app_preferences.dart';
import 'package:just_utilities/src/repositories/shared/home_repository.dart';
import 'package:just_utilities/src/services/backup/backup_files.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';
import 'package:just_utilities/src/services/prices/frankfurter.dart';
import 'package:just_utilities/src/services/prices/yahoo_finance.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fake_backup_files.dart';
import 'fake_yahoo.dart';

/// The date [pumpApp] fixes as today, so date-dependent figures don't move
/// with the calendar.
const testToday = LocalDate(2026, 11, 28);

/// The app started by [pumpApp], with what tests need to look into.
class TestApp {
  const TestApp(this.preferences, this.database);

  final AppPreferences preferences;
  final AppDatabase database;
}

/// Starts the real app on in-memory preferences (holding [preferences]) and
/// an in-memory database, both opened and prepared as `main()` does, with
/// numbers written the `en_US` way. The database is a new one filled by
/// [seed], then given [home] (ids) as home: Stocks by default; null leaves
/// home as the database has it. With [seedVersion1], it's first a version 1
/// database (from before the home list) filled by it, which the app brings
/// up to date as after an update. Yahoo and the ECB rates go to [yahoo] and
/// [fx]; without them, any request fails the test. Backups are shared to
/// and picked from [backupFiles]. [utilities] replaces the app's list of
/// utilities on its screens. [location] is where it opens; [tall] makes the
/// window 800 × 2400, so long pages are built all the way down.
Future<TestApp> pumpApp(
  WidgetTester tester, {
  Map<String, Object> preferences = const {},
  List<String>? home = const ['stocks'],
  List<Utility>? utilities,
  Future<void> Function(AppDatabase db)? seed,
  Future<void> Function(AppDatabase db)? seedVersion1,
  http.Client? yahoo,
  http.Client? fx,
  BackupFiles? backupFiles,
  String? location,
  bool tall = false,
}) async {
  if (tall) {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData(preferences);
  final appPreferences = await AppPreferences.load();
  final database = (await tester.runAsync(() async {
    final databases = MemoryDatabases();
    if (seedVersion1 != null) {
      final old = await databases.openAt(1);
      await seedVersion1(old);
      await old.close();
    }
    final db = await databases.open();
    await seed?.call(db);
    if (home != null) {
      final all = utilities ?? app_utilities.utilities;
      await HomeRepository(db).save([
        for (final (order, id) in home.indexed)
          for (final utility in all)
            if (utility.id == id) utility.copyWith(order: order),
      ]);
    }
    return db;
  }))!;
  addTearDown(database.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appPreferencesProvider.overrideWithValue(appPreferences),
        databaseProvider.overrideWithValue(database),
        numberLocaleProvider.overrideWithValue('en_US'),
        todayProvider.overrideWithValue(testToday),
        yahooFinanceProvider.overrideWithValue(
          YahooFinance(
            client: yahoo ?? offlineClient,
            baseUrl: 'https://yahoo.test',
          ),
        ),
        frankfurterProvider.overrideWithValue(
          Frankfurter(client: fx ?? offlineClient),
        ),
        backupFilesProvider.overrideWithValue(backupFiles ?? FakeBackupFiles()),
        if (utilities != null) utilitiesProvider.overrideWithValue(utilities),
      ],
      child: const JustUtilitiesApp(),
    ),
  );
  await tester.pumpAndSettle();
  if (location != null) {
    appContainer(tester).read(routerProvider).go(location);
    await tester.pumpAndSettle();
  }
  return TestApp(appPreferences, database);
}

/// The container of the app started by [pumpApp].
ProviderContainer appContainer(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(JustUtilitiesApp)));
