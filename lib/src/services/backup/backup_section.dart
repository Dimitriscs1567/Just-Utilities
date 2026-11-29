import '../../models/backup_file.dart';

/// A utility's part of the backup file.
abstract interface class BackupSection {
  /// Its key in the file (`stocks`).
  String get key;

  /// What this device has, as JSON for the file.
  Future<Object?> export();

  /// What importing [part] would do here; [part] is null when the file has
  /// none. Throws [BackupException] when it can't be read.
  Future<SectionImport> plan(Object? part);
}

/// What importing one utility's part will do, said before it's done.
abstract interface class SectionImport {
  /// Whether it adds nothing.
  bool get isEmpty;

  /// What it adds: "2 purchases of VUAA".
  List<String> get adds;

  /// What this device has already, which stays as it is: "VUAA",
  /// "16 purchases".
  List<String> get alreadyHere;

  /// What's left out, each a sentence: "Value vs invested, which the
  /// overview already shows."
  List<String> get leftOut;

  /// Adds it, and says what it added: "2 purchases".
  Future<List<String>> apply();
}
