import '../database/database_session.dart';
import 'migration.dart';

/// Version 4 (2026-12-27): the projects a payment is for, in Projects.
///
/// A payment can say which of its company's projects it's for and how much
/// of it each gets; the rest, and every payment without a project, fills
/// the company's projects in the order they started, as all of them did
/// before. Every record of the `payments` store (int key) gains a field:
///
/// - `projects`: a list of `{"projectId": 3, "amount": 2950}`, in the order
///   the user picked them: a key of the `projects` store (a project of the
///   payment's company, each once) and its part of the payment, above 0.
///
/// Payments saved before version 4 had no project, so each gets an empty
/// list. Nothing else changes (Rent's payments, in `rentPayments`, neither).
const v004PaymentProjects = Migration(version: 4, migrate: _migrate);

Future<void> _migrate(DatabaseSession stores) async {
  const payments = Collection<int>('payments');

  for (final record in await stores.find(payments)) {
    await stores.put(payments, record.key, {
      ...record.value,
      'projects': <Object?>[],
    });
  }
}
