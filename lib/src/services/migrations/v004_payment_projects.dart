import 'dart:math' as math;

import '../database/database_session.dart';
import 'migration.dart';

/// Version 4 (2026-12-27): the projects a payment belongs to, in Projects.
///
/// Until version 3 a company's payments were added up and filled its
/// projects in the order they started, worked out anew every time. From
/// version 4 each payment belongs to projects of its company and stays with
/// them. Every record of the `payments` store (int key) gains a field:
///
/// - `projects`: a list of `{"projectId": 3, "amount": 2950}`: a key of the
///   `projects` store (a project of the payment's company, each once) and
///   its part of the payment (above 0, to the cent), in the order the
///   payment pays them.
///
/// Payments saved before version 4 are connected as they were counted: see
/// [connectPayments]. Nothing else changes (Rent's payments, in
/// `rentPayments`, neither).
const v004PaymentProjects = Migration(version: 4, migrate: connectPayments);

/// Gives every record of the `payments` store its `projects`, and connects
/// what a payment has without a project (all of it before version 4) to
/// projects of its company:
///
/// - each company's payments in date order, those of a day by key;
/// - each to the company's projects by start date, those of a day by key,
///   each up to what it still owes: its hours in the `hours` store × its
///   `rate`, or its `fixedPrice`, less its parts of payments;
/// - what's beyond everything owed stays on the payment's last project, or
///   on the company's newest when it reached none.
///
/// Parts a payment has already stay as they are. A company without projects
/// has nothing to connect its payments to: they keep what they have.
Future<void> connectPayments(DatabaseSession stores) async {
  const projects = Collection<int>('projects');
  const hours = Collection<int>('hours');
  const payments = Collection<int>('payments');

  final hoursOf = <int, double>{};
  for (final record in await stores.find(hours)) {
    final id = record.value['projectId']! as int;
    hoursOf[id] = (hoursOf[id] ?? 0) + (record.value['hours']! as num);
  }

  // Each company's projects in start order, and what each still owes.
  final projectsOf = <int, List<int>>{};
  final owed = <int, double>{};
  for (final record in await stores.find(
    projects,
    const DataQuery(sortBy: ['start', DataQuery.key]),
  )) {
    final value = record.value;
    projectsOf
        .putIfAbsent(value['companyId']! as int, () => [])
        .add(record.key);
    final rate = value['rate'] as num?;
    owed[record.key] = _cents(
      rate == null
          ? value['fixedPrice'] as num? ?? 0
          : (hoursOf[record.key] ?? 0) * rate,
    );
  }

  final records = await stores.find(
    payments,
    const DataQuery(sortBy: ['date', DataQuery.key]),
  );
  // Each payment's parts by project, in its order.
  final partsOf = <int, Map<int, double>>{};
  for (final record in records) {
    final parts = partsOf[record.key] = {};
    for (final item in record.value['projects'] as List<Object?>? ?? const []) {
      final part = item! as Map<String, Object?>;
      final id = part['projectId']! as int;
      final amount = (part['amount']! as num).toDouble();
      parts[id] = amount;
      owed[id] = (owed[id] ?? 0) - amount;
    }
  }

  for (final record in records) {
    final parts = partsOf[record.key]!;
    void give(int id, double amount) {
      parts[id] = _cents((parts[id] ?? 0) + amount);
      owed[id] = (owed[id] ?? 0) - amount;
    }

    final own = projectsOf[record.value['companyId']! as int] ?? const [];
    var rest = _cents(
      (record.value['amount']! as num) -
          parts.values.fold(0.0, (sum, part) => sum + part),
    );
    for (final id in own) {
      final part = _cents(math.min(rest, owed[id]!));
      if (part <= 0) continue;
      give(id, part);
      rest = _cents(rest - part);
    }
    if (rest > 0 && own.isNotEmpty) {
      give(parts.isEmpty ? own.last : parts.keys.last, rest);
    }
    await stores.put(payments, record.key, {
      ...record.value,
      'projects': <Object?>[
        for (final MapEntry(key: id, value: amount) in parts.entries)
          <String, Object?>{'projectId': id, 'amount': amount},
      ],
    });
  }
}

/// Money to the cent, without the noise its sums carry in doubles.
double _cents(num value) => (value * 100).roundToDouble() / 100;
