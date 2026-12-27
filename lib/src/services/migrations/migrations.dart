import '../database/database_session.dart';
import 'migration.dart';
import 'v002_home_list.dart';
import 'v003_other_savings.dart';
import 'v004_payment_projects.dart';
import 'v005_archived_projects.dart';

export 'memory_stores.dart';
export 'migration.dart';

/// Every change of the format the database and backup files share, in
/// version order. Each brings stores from the version before it to its own;
/// version 1, the first format, needs none. A new migration goes at the
/// end, in a file of its own (see [Migration]).
const migrations = <Migration>[
  v002HomeList,
  v003OtherSavings,
  v004PaymentProjects,
  v005ArchivedProjects,
];

/// The format this version of the app saves its database and writes its
/// backups in: the newest migration's version.
int get schemaVersion => migrations.isEmpty ? 1 : migrations.last.version;

/// Brings [stores], saved at version [from], to [to] ([schemaVersion] when
/// not given) by running, in order, every migration after [from] up to
/// [to].
Future<void> runMigrations(
  DatabaseSession stores, {
  required int from,
  int? to,
}) async {
  final target = to ?? schemaVersion;
  for (final migration in migrations) {
    if (migration.version > from && migration.version <= target) {
      await migration.migrate(stores);
    }
  }
}
