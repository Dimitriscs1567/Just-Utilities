import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/app.dart';
import 'package:just_utilities/src/core/database/app_database.dart';
import 'package:just_utilities/src/core/preferences.dart';
import 'package:just_utilities/src/utilities/stocks/services/frankfurter.dart';
import 'package:just_utilities/src/utilities/stocks/services/yahoo_finance.dart';
import 'package:just_utilities/src/utilities/stocks/state/providers.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fake_yahoo.dart';

/// The app started by [pumpApp], with what tests need to look into.
class TestApp {
  const TestApp(this.preferences, this.database);

  final AppPreferences preferences;
  final Database database;
}

/// Starts the real app on in-memory preferences (holding [preferences]) and
/// an in-memory database, with no network: Yahoo and the ECB rates fail the
/// test if they're called.
Future<TestApp> pumpApp(
  WidgetTester tester, {
  Map<String, Object> preferences = const {},
}) async {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData(preferences);
  final appPreferences = await AppPreferences.load();
  final database = (await tester.runAsync(
    () => newDatabaseFactoryMemory().openDatabase('test.db'),
  ))!;
  addTearDown(database.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appPreferencesProvider.overrideWithValue(appPreferences),
        databaseProvider.overrideWithValue(database),
        yahooFinanceProvider.overrideWithValue(
          YahooFinance(client: offlineClient, baseUrl: 'https://yahoo.test'),
        ),
        frankfurterProvider.overrideWithValue(
          Frankfurter(client: offlineClient),
        ),
      ],
      child: const JustUtilitiesApp(),
    ),
  );
  await tester.pumpAndSettle();
  return TestApp(appPreferences, database);
}

/// The container of the app started by [pumpApp].
ProviderContainer appContainer(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(JustUtilitiesApp)));
