import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/core/preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Fails the test if asked: only preferences from before the home list ask.
Future<List<String>> notAsked() =>
    fail('utilitiesWithData was asked for current preferences');

void main() {
  test('new preferences save their format version, 2, with nothing on '
      'home', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();

    final preferences = await AppPreferences.load(utilitiesWithData: notAsked);

    expect(preferences.savedVersion, 2);
    expect(preferences.themeMode, ThemeMode.system);
    expect(preferences.home, isEmpty);
  });

  test('saved preferences keep their values and version', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'version': 2,
          'themeMode': 'dark',
          'home': ['stocks'],
        });

    final preferences = await AppPreferences.load(utilitiesWithData: notAsked);

    expect(preferences.savedVersion, 2);
    expect(preferences.themeMode, ThemeMode.dark);
    expect(preferences.home, ['stocks']);
  });

  test('version 1 preferences get on home the utilities that have data, '
      'and keep the rest', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'version': 1,
          'themeMode': 'light',
        });

    final preferences = await AppPreferences.load(
      utilitiesWithData: () async => ['stocks'],
    );

    expect(preferences.savedVersion, 2);
    expect(preferences.home, ['stocks']);
    expect(preferences.themeMode, ThemeMode.light);
    final again = await AppPreferences.load(utilitiesWithData: notAsked);
    expect(again.home, ['stocks']);
  });

  test('the home list is saved in its order', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final preferences = await AppPreferences.load(utilitiesWithData: notAsked);

    await preferences.setHome(['b', 'a']);

    final again = await AppPreferences.load(utilitiesWithData: notAsked);
    expect(again.home, ['b', 'a']);
  });
}
