import 'dart:ui' show Size;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_utilities/src/app.dart';
import 'package:just_utilities/src/backup/backup_files.dart';
import 'package:just_utilities/src/core/database/app_database.dart';
import 'package:just_utilities/src/core/formatting.dart';
import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/core/preferences.dart';
import 'package:just_utilities/src/core/today.dart';
import 'package:just_utilities/src/routing/app_router.dart';
import 'package:just_utilities/src/utilities/stocks/services/frankfurter.dart';
import 'package:just_utilities/src/utilities/stocks/services/yahoo_finance.dart';
import 'package:just_utilities/src/utilities/stocks/state/providers.dart';
import 'package:just_utilities/src/utilities/utility.dart';
import 'package:sembast/sembast_memory.dart';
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
  final Database database;
}

/// Starts the real app on in-memory preferences and an in-memory database
/// filled by [seed], both loaded and prepared as `main()` does, with numbers
/// written the `en_US` way. The preferences are current ones with [home]
/// (ids) on home, Stocks by default, overlaid with [preferences]; with
/// [home] null they're only [preferences] (none: a new install). Yahoo and
/// the ECB rates go to [yahoo] and [fx]; without them, any request fails
/// the test. Backups are shared to and picked from [backupFiles].
/// [utilities] replaces the app's list of utilities on its screens.
/// [location] is where it opens; [tall] makes the window 800 × 2400, so
/// long pages are built all the way down.
Future<TestApp> pumpApp(
  WidgetTester tester, {
  Map<String, Object> preferences = const {},
  List<String>? home = const ['stocks'],
  List<Utility>? utilities,
  Future<void> Function(Database db)? seed,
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
      InMemorySharedPreferencesAsync.withData({
        if (home != null) ...{'version': AppPreferences.version, 'home': home},
        ...preferences,
      });
  final (appPreferences, database) = (await tester.runAsync(() async {
    final db = await newDatabaseFactoryMemory().openDatabase('test.db');
    await seed?.call(db);
    final loaded = await AppPreferences.load(
      utilitiesWithData: () => utilitiesWithData(db),
    );
    await prepareUtilities(db);
    return (loaded, db);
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
