import '../database/database_session.dart';
import 'migration.dart';
import 'v004_payment_projects.dart';

/// Version 5 (2026-12-27): archived projects, in Projects.
///
/// A project that's paid in full can be archived: it still counts in every
/// total and chart, but it, its hours and its payments can't be changed.
/// Every record of the `projects` store (int key) gains a field:
///
/// - `archived`: the day it was archived (`yyyy-MM-dd`), or null while it's
///   open.
///
/// Projects saved before version 5 weren't archived, so each gets null.
///
/// Payments saved at version 4 while a payment could still be without a
/// project are connected as version 4 connects them now
/// ([connectPayments]); it leaves the others as they are.
const v005ArchivedProjects = Migration(version: 5, migrate: _migrate);

Future<void> _migrate(DatabaseSession stores) async {
  const projects = Collection<int>('projects');

  for (final record in await stores.find(projects)) {
    await stores.put(projects, record.key, {...record.value, 'archived': null});
  }
  await connectPayments(stores);
}
