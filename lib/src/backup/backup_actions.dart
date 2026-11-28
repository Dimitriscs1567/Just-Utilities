import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/local_date.dart';
import '../core/today.dart';
import '../utilities/utility.dart';
import 'backup_file.dart';
import 'backup_files.dart';
import 'backup_section.dart';

final backupActionsProvider = Provider<BackupActions>(BackupActions.new);

/// Exports and imports the backup file (Settings → Backup), with every
/// utility's part.
class BackupActions {
  BackupActions(this._ref);

  final Ref _ref;

  /// The name of a backup exported on [date].
  static String fileName(LocalDate date) => 'just_utilities_backup_$date.json';

  /// The backup of everything on this device now.
  Future<BackupFile> file() async {
    final sections = _ref.read(backupSectionsProvider);
    return BackupFile(
      exportedAt: _ref.read(clockProvider)().toUtc(),
      parts: {
        for (final section in sections) section.key: await section.export(),
      },
    );
  }

  /// Exports everything; [origin] is where the share sheet points from on
  /// iPad and macOS.
  Future<void> export({Rect? origin}) async {
    final backup = await file();
    await _ref
        .read(backupFilesProvider)
        .export(
          backup.encode(),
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

  /// What importing the backup in [bytes] would do.
  Future<PendingImport> read(List<int> bytes) async {
    final backup = BackupFile.decode(bytes);
    final sections = _ref.read(backupSectionsProvider);
    return PendingImport(
      madeAt: backup.exportedAt,
      sections: [
        for (final section in sections)
          await section.plan(backup.parts[section.key]),
      ],
    );
  }
}

/// A backup that has been read and waits for the user's go-ahead.
class PendingImport {
  const PendingImport({required this.madeAt, required this.sections});

  /// When it was exported; null if the file doesn't say.
  final DateTime? madeAt;
  final List<SectionImport> sections;

  bool get isEmpty => sections.every((section) => section.isEmpty);

  List<String> get adds => [for (final section in sections) ...section.adds];

  List<String> get alreadyHere => [
    for (final section in sections) ...section.alreadyHere,
  ];

  List<String> get leftOut => [
    for (final section in sections) ...section.leftOut,
  ];

  /// Imports it, and says what it added: "2 purchases", "1 chart".
  Future<List<String>> apply() async => [
    for (final section in sections) ...await section.apply(),
  ];
}
