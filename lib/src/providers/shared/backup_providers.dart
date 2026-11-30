import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shared/backup_file.dart';
import '../../models/shared/local_date.dart';
import '../../services/backup/backup_codec.dart';
import '../../services/backup/backup_files.dart';
import '../../services/backup/backup_section.dart';
import 'home_providers.dart';
import 'today_providers.dart';
import 'utilities_providers.dart';

/// Shares an exported backup and picks one to import; tests replace it.
final backupFilesProvider = Provider<BackupFiles>(
  (ref) => const PlatformBackupFiles(),
);

final backupActionsProvider = Provider<BackupActions>(BackupActions.new);

/// Exports and imports the backup file (Settings → Backup), with every
/// utility's part.
class BackupActions {
  BackupActions(this._ref);

  final Ref _ref;

  /// The name of a backup exported on [date].
  static String fileName(LocalDate date) => 'just_utilities_backup_$date.json';

  /// The backup of everything on this device now: every section's stores.
  Future<BackupFile> file() async {
    final sections = _ref.read(backupSectionsProvider);
    return BackupFile(
      exportedAt: _ref.read(clockProvider)().toUtc(),
      stores: {for (final section in sections) ...await section.export()},
    );
  }

  /// Exports everything; [origin] is where the share sheet points from on
  /// iPad and macOS.
  Future<void> export({Rect? origin}) async {
    final backup = await file();
    await _ref
        .read(backupFilesProvider)
        .export(
          encodeBackup(backup),
          fileName(_ref.read(todayProvider)),
          origin: origin,
        );
  }

  /// Lets the user pick a backup, and works out what importing it would do.
  /// Null if they cancel; throws [BackupException] for a file that can't be
  /// imported.
  Future<PendingImport?> pickImport() async {
    final bytes = await _ref.read(backupFilesProvider).pick();
    return bytes == null ? null : read(bytes);
  }

  /// What importing the backup in [bytes] would do. Once imported, each
  /// utility it added something to is put on home, so no data is on the
  /// device without its tile.
  Future<PendingImport> read(List<int> bytes) async {
    final backup = await decodeBackup(bytes);
    final sections = _ref.read(backupSectionsProvider);
    final home = _ref.read(homeUtilitiesProvider.notifier);
    return PendingImport(
      madeAt: backup.exportedAt,
      sections: {
        for (final section in sections)
          section.key: await section.plan(backup.stores),
      },
      onImported: home.addIds,
    );
  }
}

/// A backup that has been read and waits for the user's go-ahead.
class PendingImport {
  const PendingImport({
    required this.madeAt,
    required this.sections,
    this.onImported,
  });

  /// When it was exported; null if the file doesn't say.
  final DateTime? madeAt;

  /// Each utility's part, by its key (the utility's id).
  final Map<String, SectionImport> sections;

  /// Told, after [apply], the keys of the parts that added something.
  final Future<void> Function(Set<String> keys)? onImported;

  bool get isEmpty => sections.values.every((section) => section.isEmpty);

  List<String> get adds => [
    for (final section in sections.values) ...section.adds,
  ];

  List<String> get alreadyHere => [
    for (final section in sections.values) ...section.alreadyHere,
  ];

  List<String> get leftOut => [
    for (final section in sections.values) ...section.leftOut,
  ];

  /// Imports it, and says what it added: "2 purchases", "1 chart".
  Future<List<String>> apply() async {
    final added = <String>[];
    final keys = <String>{};
    for (final MapEntry(:key, value: section) in sections.entries) {
      final parts = await section.apply();
      if (parts.isNotEmpty) keys.add(key);
      added.addAll(parts);
    }
    if (keys.isNotEmpty) await onImported?.call(keys);
    return added;
  }
}
