import 'dart:convert';
import 'dart:typed_data';

import '../../models/shared/backup_file.dart';
import '../migrations/migrations.dart';

/// The first version whose files carry the database's stores, in the
/// format the database and backups share. Files of older versions (1 and
/// 2) were laid out per utility and aren't imported.
const firstBackupVersion = 3;

/// Reads a backup file's [bytes], bringing one saved by an older version up
/// to [schemaVersion] with the migrations the database runs
/// ([migrateBackupStores]). Throws [BackupException] for anything that
/// can't be imported.
Future<BackupFile> decodeBackup(List<int> bytes) async {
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
  if (version > schemaVersion) {
    throw BackupException(
      "It's from a newer version of Just Utilities (backup version "
      '$version). Update the app, then import it again.',
    );
  }
  if (version < firstBackupVersion) {
    throw BackupException(
      "It's from an older version of Just Utilities (backup version "
      "$version), which this version can't import. Make a new backup with "
      'an up-to-date Just Utilities and import that.',
    );
  }
  final file = BackupFile.fromJson(decoded);
  return BackupFile(
    exportedAt: file.exportedAt,
    stores: await migrateBackupStores(file.stores, from: version),
  );
}

/// [stores], saved at version [from], brought to [schemaVersion] by the
/// migrations the database runs, on a copy held in memory ([MemoryStores]).
/// Throws [BackupException] when they can't be migrated (records that
/// aren't what that version saved).
Future<Map<String, List<BackupRecord>>> migrateBackupStores(
  Map<String, List<BackupRecord>> stores, {
  required int from,
}) async {
  if (from == schemaVersion) return stores;
  final memory = MemoryStores({
    for (final MapEntry(key: name, value: records) in stores.entries)
      name: {for (final record in records) record.key: record.value},
  });
  try {
    await runMigrations(memory, from: from);
  } on Object {
    throw const BackupException.damaged();
  }
  return {
    for (final MapEntry(key: name, value: records) in memory.stores.entries)
      name: [
        for (final MapEntry(:key, :value) in records.entries)
          BackupRecord(key, value),
      ],
  };
}

/// [file]'s bytes in [schemaVersion]: indented JSON, so it can be read in a
/// text editor.
Uint8List encodeBackup(BackupFile file) => utf8.encode(
  const JsonEncoder.withIndent('  ')
      .convert(file.toJson(version: schemaVersion)),
);
