import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/projects_math.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';

/// The overview's totals, in the totals' currency: what's still owed, what
/// the work earned and what's been paid, and this month's hours and money.
class ProjectsTotalsCard extends ConsumerWidget {
  const ProjectsTotalsCard({
    required this.totals,
    required this.currency,
    super.key,
  });

  final ProjectsTotals totals;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final month = YearMonth.of(ref.watch(todayProvider));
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
            Text('Still owed', style: secondary),
            Text(money(totals.owed), style: theme.textTheme.headlineSmall),
            Text(
              [
                'Earned ${money(totals.earned)}',
                'paid ${money(totals.paid)}',
                if (totals.ahead > 0) '${money(totals.ahead)} paid ahead',
              ].join(' · '),
              style: secondary,
            ),
            Text(
              '${formats.longMonthName(month)}: '
              '${totals.monthHours > 0 ? '${formats.hours(totals.monthHours)} · ${money(totals.monthEarned)}' : 'no hours yet'}',
              style: secondary,
            ),
          ],
        ),
      ),
    );
  }
}
