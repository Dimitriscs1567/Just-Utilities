import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/payment.dart';
import '../../../models/projects/projects_math.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/projects/projects_providers.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../utils/formatting.dart';
import '../shared/projects_deletes.dart';
import '../shared/row_lock.dart';
import '../shared/row_menu.dart';

/// A company's payments by month, newest first: a card a month headed by
/// the month and its total, then each payment's date, the projects it
/// belongs to and its amount, with a ⋮ with Edit and Delete, or a lock when
/// one of its projects is archived.
class PaymentsList extends ConsumerWidget {
  const PaymentsList({required this.status, super.key});

  final CompanyStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final company = status.company;
    final money = ref.watch(companyMoneyProvider(company.currency));
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final sorted = [...status.payments]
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
                        money.amount(
                          payments.fold(0, (sum, p) => sum + p.amount),
                        ),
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
                                formats.date(payment.date),
                                style: theme.textTheme.bodyLarge,
                              ),
                              Text(
                                paymentProjects(payment, status, money),
                                style: secondary,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          money.amount(payment.amount),
                          style: theme.textTheme.bodyLarge,
                        ),
                        switch (status.archivedOf(payment)) {
                          [] => RowMenu(
                            tooltip: 'Payment options',
                            onEdit: () => context.go(
                              '/projects/companies/${company.id}/payments/'
                              '${payment.id}',
                            ),
                            onDelete: () =>
                                deletePayment(context, ref, payment, status),
                          ),
                          final archived => RowLock(
                            reason:
                                '${joinWithAnd([for (final project in archived) project.name])} '
                                '${archived.length == 1 ? 'is' : 'are'} '
                                "archived, so this payment can't be changed",
                          ),
                        },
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
