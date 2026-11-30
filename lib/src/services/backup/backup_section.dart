import '../../models/shared/backup_file.dart';

/// A utility's part of the backup: the database's stores that hold its
/// user's data, which the file carries record for record.
abstract interface class BackupSection {
  /// Its utility's id (`stocks`).
  String get key;

  /// Every record of its stores on this device, by store, as the database
  /// keeps them.
  Future<Map<String, List<BackupRecord>>> export();

  /// What importing a backup whose stores are [stores] (in the current
  /// version; a store the file lacks is missing) would do. Throws
  /// [BackupException] when its stores can't be read.
  Future<SectionImport> plan(Map<String, List<BackupRecord>> stores);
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
