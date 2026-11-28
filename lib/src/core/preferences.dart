import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user's preferences, kept with shared_preferences. App data (stocks,
/// purchases, …) lives in the database instead.
class AppPreferences {
  AppPreferences(this._prefs);

  static const _themeModeKey = 'themeMode';
  static const _keys = {_themeModeKey};

  final SharedPreferencesWithCache _prefs;

  /// Reads all preferences once; later reads come from the cache.
  static Future<AppPreferences> load() async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(allowList: _keys),
    );
    return AppPreferences(prefs);
  }

  /// Follows the system unless the user picked light or dark.
  ThemeMode get themeMode => switch (_prefs.getString(_themeModeKey)) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  Future<void> setThemeMode(ThemeMode mode) =>
      _prefs.setString(_themeModeKey, mode.name);
}

/// Loaded in `main()` before the app starts and provided with an override.
final appPreferencesProvider = Provider<AppPreferences>(
  (ref) => throw UnimplementedError('appPreferencesProvider is overridden'),
);

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.read(appPreferencesProvider).themeMode;

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(appPreferencesProvider).setThemeMode(mode);
  }
}
