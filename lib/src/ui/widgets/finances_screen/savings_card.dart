import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/finances/finances_math.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import '../../theme/app_theme.dart';

/// The Savings tab's card: the latest balance and what its month saved
/// (naming the part saved elsewhere), the latest year's savings (a month on
/// average, the share of net pay), and a month on average since the first
/// balance. One-offs are left out of the savings.
class SavingsCard extends ConsumerWidget {
  const SavingsCard({required this.summary, required this.currency, super.key});

  final SavingsSummary summary;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final finance = FinanceColors.of(context);
    final formats = ref.watch(formatsProvider);
    final thisYear = ref.watch(todayProvider).year;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final latest = summary.latest;
    final saved = latest.saved;
    final year = summary.year;
    final perMonth = summary.sinceStart.perMonth;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Balance · end of ${formats.month(latest.month)}',
              style: secondary,
            ),
            Text(
              formats.wholeMoney(latest.amount, currency),
              style: theme.textTheme.headlineSmall,
            ),
            if (saved != null)
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text:
                          '${formats.signedWholeMoney(saved, currency)} in '
                          '${formats.monthName(latest.month)}'
                          '${latest.oneOff ? ' · one-off' : ''}',
                      style: TextStyle(color: finance.forValue(saved)),
                    ),
                    if (latest.otherSavings > 0)
                      TextSpan(
                        text:
                            ' · '
                            '${formats.wholeMoney(latest.otherSavings, currency)}'
                            ' elsewhere',
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                style: theme.textTheme.bodyLarge,
              ),
            if (!year.total.isEmpty) ...[
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: year.year == thisYear
                          ? 'This year '
                          : 'In ${year.year} ',
                    ),
                    TextSpan(
                      text: formats.signedWholeMoney(
                        year.total.saved,
                        currency,
                      ),
                      style: TextStyle(
                        color: finance.forValue(year.total.saved),
                      ),
                    ),
                    if (year.total.perMonth case final perMonth?)
                      TextSpan(
                        text:
                            ' · ${formats.wholeMoney(perMonth, currency)} a '
                            'month',
                      ),
                    if (year.total.shareOfNetPay case final share?)
                      TextSpan(
                        text: ' · ${formats.shortPercent(share)} of net pay',
                      ),
                  ],
                ),
                style: secondary,
              ),
            ],
            if (perMonth != null)
              Text(
                'Since ${formats.month(summary.first)}: '
                '${formats.signedWholeMoney(perMonth, currency)} a month'
                '${summary.hasOneOffs ? ', one-offs left out' : ''}',
                style: secondary,
              ),
          ],
        ),
      ),
    );
  }
}
