import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user's preferences, kept with shared_preferences: the theme and the
/// utilities on home. App data (stocks, purchases, …) lives in the database
/// instead.
class AppPreferences {
  AppPreferences(this._prefs);

  /// The format of what's saved here. When it changes, bump it and migrate
  /// the older versions in [load]. Version 2 added the home list; version 1
  /// showed every utility on home.
  static const version = 2;

  static const _versionKey = 'version';
  static const _themeModeKey = 'themeMode';
  static const _homeKey = 'home';
  static const _keys = {_versionKey, _themeModeKey, _homeKey};

  final SharedPreferencesWithCache _prefs;

  /// Reads all preferences once (later reads come from the cache) and
  /// brings older ones to this [version]. Preferences from before the home
  /// list get on home every utility that [utilitiesWithData] names, so no
  /// device has data without its tile; a new install starts with an empty
  /// home.
  static Future<AppPreferences> load({
    required Future<List<String>> Function() utilitiesWithData,
  }) async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(allowList: _keys),
    );
    final saved = prefs.getInt(_versionKey);
    if (saved == null) {
      await prefs.setInt(_versionKey, version);
    } else if (saved < version) {
      if (saved < 2) {
        await prefs.setStringList(_homeKey, await utilitiesWithData());
      }
      await prefs.setInt(_versionKey, version);
    }
    return AppPreferences(prefs);
  }

  /// The [version] of the saved preferences.
  int? get savedVersion => _prefs.getInt(_versionKey);

  /// Follows the system unless the user picked light or dark.
  ThemeMode get themeMode => switch (_prefs.getString(_themeModeKey)) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  Future<void> setThemeMode(ThemeMode mode) =>
      _prefs.setString(_themeModeKey, mode.name);

  /// The ids of the utilities on home, in their order.
  List<String> get home => _prefs.getStringList(_homeKey) ?? const [];

  Future<void> setHome(List<String> ids) => _prefs.setStringList(_homeKey, ids);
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
