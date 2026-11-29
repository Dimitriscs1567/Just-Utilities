import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:just_utilities/src/services/backup/backup_files.dart';

/// [BackupFiles] for tests: keeps what's exported, and gives [toPick] to an
/// import.
class FakeBackupFiles implements BackupFiles {
  FakeBackupFiles({this.toPick});

  /// The file an import picks; null is a cancelled picker.
  Uint8List? toPick;

  /// Every export, by file name.
  final exported = <(String name, Uint8List bytes)>[];

  @override
  Future<void> export(Uint8List bytes, String name, {Rect? origin}) async =>
      exported.add((name, bytes));

  @override
  Future<Uint8List?> pick() async => toPick;
}
