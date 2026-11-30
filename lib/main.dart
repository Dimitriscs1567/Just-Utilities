import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/providers/shared/database_provider.dart';
import 'src/providers/shared/preferences_providers.dart';
import 'src/repositories/shared/app_preferences.dart';
import 'src/services/database/app_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Web URLs without the '#' (/stocks instead of /#/stocks); does nothing
  // on other platforms. The web server must answer unknown paths with
  // index.html (see README).
  usePathUrlStrategy();
  // Opening the database migrates one saved by an older version.
  final (preferences, database) = await (
    AppPreferences.load(),
    openAppDatabase(),
  ).wait;
  runApp(
    ProviderScope(
      overrides: [
        appPreferencesProvider.overrideWithValue(preferences),
        databaseProvider.overrideWithValue(database),
      ],
      child: const JustUtilitiesApp(),
    ),
  );
}
