import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/core/database/app_database.dart';
import 'src/core/preferences.dart';
import 'src/utilities/utility.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Web URLs without the '#' (/stocks instead of /#/stocks); does nothing
  // on other platforms. The web server must answer unknown paths with
  // index.html (see README).
  usePathUrlStrategy();
  // Both load together; preferences from before the home list wait for the
  // database to say which utilities have data.
  final opening = openAppDatabase();
  final (preferences, database) = await (
    AppPreferences.load(
      utilitiesWithData: () async => utilitiesWithData(await opening),
    ),
    opening,
  ).wait;
  await prepareUtilities(database);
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
