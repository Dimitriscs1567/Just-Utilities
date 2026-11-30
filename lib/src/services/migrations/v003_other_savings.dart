import '../database/database_session.dart';
import 'migration.dart';

/// Version 3 (2026-11-30): other savings on Finances' balances.
///
/// A balance can say how much was saved elsewhere (a fund, a pension)
/// besides what's in the bank; it counts in the month's savings, not in the
/// balance. Every record of the `balances` store (int key) gains a field:
///
/// - `otherSavings`: a number of 0 or more, in the balance's `currency`.
///
/// Balances saved before version 3 had none, so each gets `0`. Nothing else
/// changes.
const v003OtherSavings = Migration(version: 3, migrate: _migrate);

Future<void> _migrate(DatabaseSession stores) async {
  const balances = Collection<int>('balances');

  for (final record in await stores.find(balances)) {
    await stores.put(balances, record.key, {
      ...record.value,
      'otherSavings': 0,
    });
  }
}
