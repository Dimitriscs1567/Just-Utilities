import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/core/preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('preferences save their format version, 1', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();

    final preferences = await AppPreferences.load();

    expect(preferences.savedVersion, 1);
    expect(preferences.themeMode, ThemeMode.system);
  });

  test('saved preferences keep their values and version', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'version': 1,
          'themeMode': 'dark',
        });

    final preferences = await AppPreferences.load();

    expect(preferences.savedVersion, 1);
    expect(preferences.themeMode, ThemeMode.dark);
  });
}
