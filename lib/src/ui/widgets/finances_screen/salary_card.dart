import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/finances/finances_math.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';

/// The Salary tab's card: the latest month's net, gross and tax, the latest
/// year's, and the totals since the first salary. A total's tax % weighs
/// each month by its gross.
class SalaryCard extends ConsumerWidget {
  const SalaryCard({required this.summary, required this.currency, super.key});

  final SalarySummary summary;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final thisYear = ref.watch(todayProvider).year;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final latest = summary.latest;
    final year = summary.year;
    final all = summary.sinceStart;
    String money(double value) => formats.wholeMoney(value, currency);
    String tax(double? fraction) =>
        fraction == null ? '' : ' · tax ${formats.shortPercent(fraction)}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Salary · ${formats.month(latest.month)}', style: secondary),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: money(latest.net),
                    style: theme.textTheme.headlineSmall,
                  ),
                  TextSpan(text: '  net', style: secondary),
                ],
              ),
            ),
            Text(
              '${money(latest.gross)} gross · tax ${money(latest.tax)} '
              '(${formats.shortPercent(latest.taxFraction)})',
              style: secondary,
            ),
            const SizedBox(height: 6),
            Text(
              '${year.year == thisYear ? 'This year' : 'In ${year.year}'} '
              '${money(year.total.net)} net · ${money(year.total.gross)} '
              'gross${tax(year.total.taxFraction)}',
              style: secondary,
            ),
            Text(
              'Since ${formats.month(summary.first)}: ${money(all.net)} net'
              '${tax(all.taxFraction)}',
              style: secondary,
            ),
          ],
        ),
      ),
    );
  }
}
