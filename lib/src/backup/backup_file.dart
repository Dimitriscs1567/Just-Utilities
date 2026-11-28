import 'dart:convert';
import 'dart:typed_data';

/// Marks a file as a Just Utilities backup.
const backupApp = 'just_utilities';

/// The backup format this version of the app writes and reads. When the
/// format changes, bump it and add a migration from the previous version to
/// [backupMigrations], so older backups keep importing.
const backupVersion = 1;

/// Turns a backup of version `n` (the key) into one of version `n + 1`.
/// Empty while version 1 is the only one.
final backupMigrations =
    <int, Map<String, Object?> Function(Map<String, Object?> json)>{};

/// Why a file can't be imported, in words for the user.
class BackupException implements Exception {
  const BackupException(this.message);

  const BackupException.damaged()
    : message = "It isn't a Just Utilities backup, or it's damaged.";

  final String message;

  @override
  String toString() => 'BackupException($message)';
}

/// A backup file: when it was made, and each utility's part by its key
/// (`stocks`).
class BackupFile {
  const BackupFile({required this.exportedAt, required this.parts});

  /// Reads [bytes], bringing an older version up to [backupVersion]. Throws
  /// [BackupException] for anything else.
  factory BackupFile.decode(List<int> bytes) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const BackupException.damaged();
    }
    if (decoded is! Map<String, Object?> || decoded['app'] != backupApp) {
      throw const BackupException.damaged();
    }
    var json = decoded;
    final version = json['version'];
    if (version is! int || version < 1) throw const BackupException.damaged();
    if (version > backupVersion) {
      throw BackupException(
        "It's from a newer version of Just Utilities (backup version "
        '$version). Update the app, then import it again.',
      );
    }
    for (var from = version; from < backupVersion; from++) {
      json = backupMigrations[from]!(json);
    }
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

  /// When it was exported; null if the file doesn't say.
  final DateTime? exportedAt;

  /// Each utility's part, by its key.
  final Map<String, Object?> parts;

  /// The file's bytes: indented JSON, so it can be read in a text editor.
  Uint8List encode() => utf8.encode(
    const JsonEncoder.withIndent('  ').convert({
      'app': backupApp,
      'version': backupVersion,
      'exportedAt': exportedAt?.toUtc().toIso8601String(),
      ...parts,
    }),
  );
}
