import 'backup_migration.dart';

/// Every change of the backup file's format, in version order. Each turns a
/// file of the version before it into one of its own; version 1, the first
/// format, needs none (there are none yet), and the newest one's version is
/// the one files are written in ([backupVersion]). A new migration goes at
/// the end, in a file of its own (see [BackupMigration]).
const backupMigrations = <BackupMigration>[];

/// The backup format this version of the app writes and reads.
int get backupVersion =>
    backupMigrations.isEmpty ? 1 : backupMigrations.last.version;

/// [json], a file of [version], brought to [backupVersion] by every
/// migration after [version], in order.
Map<String, Object?> migrateBackup(Map<String, Object?> json, int version) {
  var migrated = json;
  for (final migration in backupMigrations) {
    if (migration.version > version) migrated = migration.migrate(migrated);
  }
  return migrated;
}
