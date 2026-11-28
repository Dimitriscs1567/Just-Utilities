import 'dart:ui' show Rect;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Hands an exported backup over, and picks one to import, the platform's
/// way. Tests replace it.
abstract interface class BackupFiles {
  /// Offers [bytes] as the file [name]: the share sheet (pointing from
  /// [origin] on iPad and macOS), a Save dialog on Linux, whose share sheet
  /// can't take files, and a download in a browser that can't share files.
  Future<void> export(Uint8List bytes, String name, {Rect? origin});

  /// The bytes of a file the user picks; null if they cancel.
  Future<Uint8List?> pick();
}

final backupFilesProvider = Provider<BackupFiles>(
  (ref) => const PlatformBackupFiles(),
);

/// [BackupFiles] with share_plus and file_picker.
class PlatformBackupFiles implements BackupFiles {
  const PlatformBackupFiles();

  static const _mimeType = 'application/json';

  static bool get _linux =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

  /// Android and iOS filter files by their type, which a backup that came
  /// through a share or a cloud drive may not be labelled with; there the
  /// picker shows every file, and the import checks it.
  static bool get _phone =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> export(Uint8List bytes, String name, {Rect? origin}) async {
    if (_linux) {
      await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: _mimeType,
        dialogTitle: 'Export backup',
      );
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: _mimeType)],
        fileNameOverrides: [name],
        sharePositionOrigin: origin,
      ),
    );
  }

  @override
  Future<Uint8List?> pick() async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Import backup',
      type: _phone ? FileType.any : FileType.custom,
      allowedExtensions: _phone ? null : const ['json'],
    );
    return file?.readAsBytes();
  }
}
