import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/rent/rent_change.dart';
import '../../../models/rent/rent_math.dart';
import '../../../models/rent/rent_payment.dart';
import '../../../providers/rent/rent_actions.dart';
import '../../../providers/rent/rent_providers.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../utils/formatting.dart';
import '../shared/confirm_dialog.dart';
import 'payment_amounts.dart';

/// Asks, then deletes [status]'s rent with its changes and payments; true
/// when it did. Once the user agrees, [leave] goes away from the rent's
/// pages first.
Future<bool> deleteRent(
  BuildContext context,
  WidgetRef ref,
  RentStatus status, {
  VoidCallback? leave,
}) async {
  final formats = ref.read(formatsProvider);
  final actions = ref.read(rentActionsProvider);
  final parts = [
    if (status.payments.isNotEmpty)
      formats.count(status.payments.length, 'payment', 'payments'),
    if (status.changes.isNotEmpty)
      formats.count(status.changes.length, 'rent change', 'rent changes'),
  ];
  final confirmed = await confirmDelete(
    context,
    title: 'Delete ${status.rent.name}?',
    message: parts.isEmpty
        ? 'It has no payments.'
        : 'This deletes its ${joinWithAnd(parts)} from this device. It '
              "can't be undone.",
  );
  if (confirmed) {
    leave?.call();
    await actions.deleteRent(status.rent);
  }
  return confirmed;
}

/// Asks, then deletes [payment] of [status]'s rent; true when it did.
Future<bool> deleteRentPayment(
  BuildContext context,
  WidgetRef ref,
  RentPayment payment,
  RentStatus status,
) async {
  final formats = ref.read(formatsProvider);
  final money = ref.read(rentMoneyProvider(status.rent.currency));
  final actions = ref.read(rentActionsProvider);
  final confirmed = await confirmDelete(
    context,
    title: 'Delete this payment?',
    message:
        '${formats.date(payment.date)} · '
        '${paymentAmount(formats, payment, money)}',
  );
  if (confirmed) await actions.deletePayment(payment);
  return confirmed;
}

/// Asks, then deletes [change] of [work]'s rent; true when it did. The
/// question says what the rent stays from then on.
Future<bool> deleteRentChange(
  BuildContext context,
  WidgetRef ref,
  RentChange change,
  RentWork work,
) async {
  final formats = ref.read(formatsProvider);
  final actions = ref.read(rentActionsProvider);
  final money = ref.read(rentMoneyProvider(work.rent.currency));
  final before = work.rentOf(change.month.addMonths(-1));
  final confirmed = await confirmDelete(
    context,
    title: 'Delete this change?',
    message:
        'From ${formats.longMonth(change.month)} · '
        '${money.amount(change.amount)}. The rent stays '
        '${money.amount(before)} from then on.',
  );
  if (confirmed) await actions.deleteChange(change);
  return confirmed;
}
