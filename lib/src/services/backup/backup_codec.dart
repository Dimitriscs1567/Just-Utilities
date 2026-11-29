import 'dart:convert';
import 'dart:typed_data';

import '../../models/backup_file.dart';
import 'migrations/backup_migrations.dart';

/// Reads a backup file's [bytes], bringing an older version up to
/// [backupVersion] ([migrateBackup]). Throws [BackupException] for anything
/// that can't be imported.
BackupFile decodeBackup(List<int> bytes) {
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw const BackupException.damaged();
  }
  if (decoded is! Map<String, Object?> || !BackupFile.isBackup(decoded)) {
    throw const BackupException.damaged();
  }
  final version = BackupFile.versionOf(decoded);
  if (version == null || version < 1) throw const BackupException.damaged();
  if (version > backupVersion) {
    throw BackupException(
      "It's from a newer version of Just Utilities (backup version "
      '$version). Update the app, then import it again.',
    );
  }
  return BackupFile.fromJson(migrateBackup(decoded, version));
}

/// [file]'s bytes in [backupVersion]: indented JSON, so it can be read in a
/// text editor.
Uint8List encodeBackup(BackupFile file) => utf8.encode(
  const JsonEncoder.withIndent('  ')
      .convert(file.toJson(version: backupVersion)),
);
