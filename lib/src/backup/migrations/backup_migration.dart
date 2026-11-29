/// One change of the backup file's format: [migrate] turns the JSON of a
/// file of version [version] − 1 into the JSON of [version].
///
/// Each migration lives in a file of its own in this folder, named after
/// its version (`v002_….dart`), whose comment says exactly what it changes,
/// and is listed in `backup_migrations.dart`.
///
/// Like the database's migrations, it works on the JSON as files of that
/// version were written, never through today's models: those follow the
/// current format, while a migration has to keep reading every older file
/// the same way.
class BackupMigration {
  const BackupMigration({required this.version, required this.migrate});

  /// The version it brings the file to.
  final int version;

  final Map<String, Object?> Function(Map<String, Object?> json) migrate;
}
