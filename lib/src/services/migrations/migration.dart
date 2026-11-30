import '../database/database_session.dart';

/// One change of the format the app keeps its data in: [migrate] brings
/// stores saved at version [version] − 1 to [version].
///
/// The database and backup files share the format, so they share the
/// migrations: [migrate] works on a [DatabaseSession], which is the app's
/// database while it opens (`services/database/`) or a backup file's
/// stores held in memory while it's read ([MemoryStores],
/// `services/backup/`). A store a backup doesn't carry is empty there.
///
/// Each migration lives in a file of its own in this folder, named after
/// its version (`v002_home_list.dart`), whose comment says exactly what it
/// changes, and is listed in `migrations.dart`. It works on the records as
/// they were stored then, by store and field name, never through today's
/// models or repositories: those follow the current format and change with
/// it, while a migration has to keep doing the same thing for every
/// database and backup still on an older version.
class Migration {
  const Migration({required this.version, required this.migrate});

  /// The version it brings the stores to.
  final int version;

  /// On the database, it runs inside the transaction that opens it and
  /// saves the new version: if it throws, nothing is changed.
  final Future<void> Function(DatabaseSession stores) migrate;
}
