import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/rent/rent_math.dart';
import '../../../models/rent/rent_payment.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/rent/rent_providers.dart';
import '../../../providers/shared/formats_providers.dart';
import '../shared/row_menu.dart';
import 'payment_amounts.dart';
import 'rent_deletes.dart';

/// A rent's payments by month, newest first: a card a month headed by the
/// month and its total, then each payment's amount ([paymentAmount]), its
/// date (and the ECB rate it was saved converted at), and a ⋮ with Edit and
/// Delete.
class RentPaymentsList extends ConsumerWidget {
  const RentPaymentsList({required this.status, super.key});

  final RentStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final rent = status.rent;
    final money = ref.watch(rentMoneyProvider(rent.currency));
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final sorted = [...status.payments]
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : (b.id ?? 0) - (a.id ?? 0);
      });
    final months = <YearMonth, List<RentPayment>>{};
    for (final payment in sorted) {
      months.putIfAbsent(YearMonth.of(payment.date), () => []).add(payment);
    }
    String dateLine(RentPayment payment) {
      final date = formats.date(payment.date);
      final conversion = payment.conversion;
      if (conversion == null) return date;
      final rate =
          'ECB 1 € = ${formats.input(conversion.perEuro(payment.currency))} kr';
      return conversion.date == payment.date
          ? '$date · $rate'
          : '$date · $rate of ${formats.dayMonth(conversion.date)}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: month, value: payments) in months.entries) ...[
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          formats.longMonth(month),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        paymentsTotal(formats, payments, money),
                        style: secondary,
                      ),
                    ],
                  ),
                ),
                for (final (index, payment) in payments.indexed) ...[
                  if (index > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  Padding(
                    padding: const EdgeInsets.only(
                      left: 16,
                      top: 4,
                      bottom: 4,
                      right: 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                paymentAmount(formats, payment, money),
                                style: theme.textTheme.bodyLarge,
                              ),
                              Text(dateLine(payment), style: secondary),
                            ],
                          ),
                        ),
                        RowMenu(
                          tooltip: 'Payment options',
                          onEdit: () => context.go(
                            '/rent/${rent.id}/payments/${payment.id}',
                          ),
                          onDelete: () =>
                              deleteRentPayment(context, ref, payment, status),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 4),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
