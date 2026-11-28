import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sembast/sembast.dart';

import 'database_opener_io.dart'
    if (dart.library.js_interop) 'database_opener_web.dart';

/// The app's sembast database: a file in the app support directory on
/// native platforms, IndexedDB on web.
const databaseName = 'just_utilities.db';

/// Bump it and add an `onVersionChanged` migration when the stored format
/// changes.
const databaseVersion = 1;

Future<Database> openAppDatabase() =>
    openDatabaseNamed(databaseName, version: databaseVersion);

/// Opened in `main()` before the app starts and provided with an override.
final databaseProvider = Provider<Database>(
  (ref) => throw UnimplementedError('databaseProvider is overridden'),
);
