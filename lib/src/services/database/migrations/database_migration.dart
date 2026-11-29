import 'package:sembast/sembast.dart';

/// One change of the database's format: [migrate] brings a database saved
/// at version [version] − 1 to [version].
///
/// Each migration lives in a file of its own in this folder, named after
/// its version (`v002_home_list.dart`), whose comment says exactly what it
/// changes, and is listed in `migrations.dart`.
///
/// A migration works on the records as they were stored then, by store and
/// field name, never through today's models or repositories: those follow
/// the current format and change with it, while a migration has to keep
/// doing the same thing for every database still on an older version.
class DatabaseMigration {
  const DatabaseMigration({required this.version, required this.migrate});

  /// The version it brings the database to.
  final int version;

  /// Runs inside the transaction that opens the database and saves the new
  /// version: if it throws, nothing is changed.
  final Future<void> Function(Database db) migrate;
}
