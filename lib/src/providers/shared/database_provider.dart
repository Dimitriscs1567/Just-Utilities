import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/database/app_database.dart';

/// The app's database, opened in `main()` before the app starts and
/// provided with an override.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider is overridden'),
);
