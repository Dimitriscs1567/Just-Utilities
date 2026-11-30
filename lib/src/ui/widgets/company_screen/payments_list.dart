import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/company.dart';
import '../../../models/projects/payment.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../shared/projects_deletes.dart';
import '../shared/row_menu.dart';

/// A company's payments by month, newest first: a card a month headed by
/// the month and its total, then each payment's date and amount with a ⋮
/// with Edit and Delete.
class PaymentsList extends ConsumerWidget {
  const PaymentsList({
    required this.payments,
    required this.company,
    super.key,
  });

  final List<Payment> payments;
  final Company company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final code = company.currency.code;
    final sorted = [...payments]
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : (b.id ?? 0) - (a.id ?? 0);
      });
    final months = <YearMonth, List<Payment>>{};
    for (final payment in sorted) {
      months.putIfAbsent(YearMonth.of(payment.date), () => []).add(payment);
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
                        formats.amount(
                          payments.fold(0.0, (sum, p) => sum + p.amount),
                          code,
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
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
                          child: Text(
                            formats.date(payment.date),
                            style: theme.textTheme.bodyLarge,
                          ),
                        ),
                        Text(
                          formats.amount(payment.amount, code),
                          style: theme.textTheme.bodyLarge,
                        ),
                        RowMenu(
                          tooltip: 'Payment options',
                          onEdit: () => context.go(
                            '/projects/companies/${company.id}/payments/'
                            '${payment.id}',
                          ),
                          onDelete: () =>
                              deletePayment(context, ref, payment, company),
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
