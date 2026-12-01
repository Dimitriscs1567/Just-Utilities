import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/rent/rent_math.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';

/// The overview's totals, in the totals' currency: what's unpaid, the rent
/// due so far and what's been paid, and this month's rent.
class RentTotalsCard extends ConsumerWidget {
  const RentTotalsCard({
    required this.totals,
    required this.currency,
    super.key,
  });

  final RentTotals totals;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final month = formats.longMonthName(YearMonth.of(ref.watch(todayProvider)));
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    String money(double value) => formats.wholeMoney(value, currency);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Unpaid', style: secondary),
            Text(money(totals.unpaid), style: theme.textTheme.headlineSmall),
            Text(
              [
                'Rent ${money(totals.due)}',
                'paid ${money(totals.paid)}',
                if (totals.ahead > 0) '${money(totals.ahead)} paid ahead',
              ].join(' · '),
              style: secondary,
            ),
            Text(
              totals.monthDue > 0
                  ? '$month: ${money(totals.monthDue)} due'
                  : '$month: nothing due',
              style: secondary,
            ),
          ],
        ),
      ),
    );
  }
}
