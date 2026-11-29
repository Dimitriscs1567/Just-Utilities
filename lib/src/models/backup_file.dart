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

/// A backup file's content in the current format: when it was made, and
/// each utility's part by its key (`stocks`). Files of every version are
/// read and written by `services/backup/backup_codec.dart`.
class BackupFile {
  const BackupFile({required this.exportedAt, required this.parts});

  /// The content of a file in the current format (its `app` and `version`
  /// already checked, and an older one migrated).
  factory BackupFile.fromJson(Map<String, Object?> json) {
    final exportedAt = json['exportedAt'];
    return BackupFile(
      exportedAt: exportedAt is String ? DateTime.tryParse(exportedAt) : null,
      parts: {
        for (final MapEntry(:key, :value) in json.entries)
          if (!_envelope.contains(key)) key: value,
      },
    );
  }

  static const _envelope = {'app', 'version', 'exportedAt'};

  /// Whether [json] is a Just Utilities backup (its `app`).
  static bool isBackup(Map<String, Object?> json) => json['app'] == backupApp;

  /// The format version [json] says it's in; null when it says none.
  static int? versionOf(Map<String, Object?> json) => switch (json['version']) {
    final int version => version,
    _ => null,
  };

  /// When it was exported; null if the file doesn't say.
  final DateTime? exportedAt;

  /// Each utility's part, by its key.
  final Map<String, Object?> parts;

  /// The file's JSON, marked as format [version] (the one this app writes).
  Map<String, Object?> toJson({required int version}) => {
    'app': backupApp,
    'version': version,
    'exportedAt': exportedAt?.toUtc().toIso8601String(),
    ...parts,
  };
}
