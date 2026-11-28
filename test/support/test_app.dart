import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/app.dart';
import 'package:just_utilities/src/core/preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Starts the real app on in-memory preferences (holding [preferences]) and
/// returns them, so tests can check what was saved.
Future<AppPreferences> pumpApp(
  WidgetTester tester, {
  Map<String, Object> preferences = const {},
}) async {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData(preferences);
  final appPreferences = await AppPreferences.load();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appPreferencesProvider.overrideWithValue(appPreferences)],
      child: const JustUtilitiesApp(),
    ),
  );
  await tester.pumpAndSettle();
  return appPreferences;
}

/// The container of the app started by [pumpApp].
ProviderContainer appContainer(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(JustUtilitiesApp)));
