import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/rent/rent_math.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../theme/app_theme.dart';

/// A rent's months by year, newest first: a card a year headed by the year
/// and its rent, then each month with its rent (or what's paid of it) and
/// what's left, or "Paid". Before its first month, when it starts.
class RentMonthsList extends ConsumerWidget {
  const RentMonthsList({required this.status, super.key});

  final RentStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final finance = FinanceColors.of(context);
    final code = status.rent.currency.code;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (!status.started) {
      final first = status.rent.firstMonth;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Starts ${formats.longMonth(first)}',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Its first month is due on ${formats.date(first.firstDay)}; '
                'payments made before then pay it.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final years = <int, List<MonthStatus>>{};
    for (final month in status.months.reversed) {
      years.putIfAbsent(month.month.year, () => []).add(month);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: year, value: months) in years.entries) ...[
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
                        child: Text('$year', style: theme.textTheme.titleSmall),
                      ),
                      Text(
                        formats.amount(
                          months.fold(0.0, (sum, month) => sum + month.rent),
                          code,
                        ),
                        style: secondary,
                      ),
                    ],
                  ),
                ),
                for (final (index, month) in months.indexed) ...[
                  if (index > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                formats.longMonth(month.month),
                                style: theme.textTheme.bodyLarge,
                              ),
                              Text(
                                month.paid > 0 && !month.paidInFull
                                    ? '${formats.amount(month.paid, code)} of '
                                          '${formats.amount(month.rent, code)} '
                                          'paid'
                                    : 'Rent ${formats.amount(month.rent, code)}',
                                style: secondary,
                              ),
                            ],
                          ),
                        ),
                        if (month.paidInFull)
                          Text(
                            'Paid',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: finance.gain,
                            ),
                          )
                        else
                          Text(
                            '${formats.amount(month.left, code)} left',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.tertiary,
                            ),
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
