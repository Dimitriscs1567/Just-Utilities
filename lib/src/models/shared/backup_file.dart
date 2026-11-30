/// Marks a file as a Just Utilities backup.
const backupApp = 'just_utilities';

/// Why a file can't be imported, in words for the user.
class BackupException implements Exception {
  const BackupException(this.message);

  const BackupException.damaged()
    : message = "It isn't a Just Utilities backup, or it's damaged.";

  final String message;

  @override
  String toString() => 'BackupException($message)';
}

/// A record of one of the database's stores as a backup carries it: its
/// key (an int or a string) and its value, both exactly as the database
/// keeps them.
class BackupRecord {
  const BackupRecord(this.key, this.value);

  /// `{"key": …, "value": {…}}`; throws [BackupException] for anything
  /// else.
  factory BackupRecord.fromJson(Object? json) => switch (json) {
    {'key': final Object key, 'value': final Map<String, Object?> value}
        when key is int || key is String =>
      BackupRecord(key, value),
    _ => throw const BackupException.damaged(),
  };

  final Object key;
  final Map<String, Object?> value;

  Map<String, Object?> toJson() => {'key': key, 'value': value};
}

/// A backup file's content: when it was made, and the database's stores
/// that hold the user's data (each utility's backup section says which),
/// with their records exactly as the database keeps them, in the format
/// the database and backups share. Files are read and written, and older
/// ones migrated, by `services/backup/backup_codec.dart`.
class BackupFile {
  const BackupFile({required this.exportedAt, required this.stores});

  /// The content of a file (its `app` and `version` already checked).
  /// Throws [BackupException] when `stores` isn't stores of records.
  factory BackupFile.fromJson(Map<String, Object?> json) {
    final exportedAt = json['exportedAt'];
    return BackupFile(
      exportedAt: exportedAt is String ? DateTime.tryParse(exportedAt) : null,
      stores: switch (json['stores']) {
        null => const {},
        final Map<String, Object?> stores => {
          for (final MapEntry(key: name, value: records) in stores.entries)
            name: switch (records) {
              final List<Object?> records => [
                for (final record in records) BackupRecord.fromJson(record),
              ],
              _ => throw const BackupException.damaged(),
            },
        },
        _ => throw const BackupException.damaged(),
      },
    );
  }

  /// Whether [json] is a Just Utilities backup (its `app`).
  static bool isBackup(Map<String, Object?> json) => json['app'] == backupApp;

  /// The format version [json] says it's in; null when it says none.
  static int? versionOf(Map<String, Object?> json) => switch (json['version']) {
    final int version => version,
    _ => null,
  };

  /// When it was exported; null if the file doesn't say.
  final DateTime? exportedAt;

  /// Each store's records, by the store's name (`purchases`).
  final Map<String, List<BackupRecord>> stores;

  /// The file's JSON, marked as format [version] (the one this app writes).
  Map<String, Object?> toJson({required int version}) => {
    'app': backupApp,
    'version': version,
    'exportedAt': exportedAt?.toUtc().toIso8601String(),
    'stores': {
      for (final MapEntry(key: name, value: records) in stores.entries)
        name: [for (final record in records) record.toJson()],
    },
  };
}
