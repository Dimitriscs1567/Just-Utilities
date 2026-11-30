import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/repositories/shared/app_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('new preferences follow the system theme and save nothing', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();

    final preferences = await AppPreferences.load();

    expect(preferences.themeMode, ThemeMode.system);
    expect(await SharedPreferencesAsync().getAll(), isEmpty);
  });

  test(
    'the theme is kept, and keys earlier builds saved are removed',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'version': 2,
            'themeMode': 'dark',
            'home': ['stocks'],
          });

      final preferences = await AppPreferences.load();

      expect(preferences.themeMode, ThemeMode.dark);
      expect(await SharedPreferencesAsync().getAll(), {'themeMode': 'dark'});
    },
  );
}
