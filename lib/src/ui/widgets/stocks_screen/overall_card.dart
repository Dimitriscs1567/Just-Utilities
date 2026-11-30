import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/stocks/holdings.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../theme/app_theme.dart';

/// Every stock together, in euros.
class OverallCard extends ConsumerWidget {
  const OverallCard({required this.portfolio, super.key});

  final Portfolio portfolio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final finance = FinanceColors.of(context);
    final formats = ref.watch(formatsProvider);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final profitFraction = portfolio.profitFraction;
    final dayChange = portfolio.dayChangeFraction;

    DateTime? session;
    for (final holding in portfolio.counted) {
      final time = holding.quote?.marketTime;
      if (time != null && (session == null || time.isAfter(session))) {
        session = time;
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Overall', style: secondary),
            if (portfolio.counted.isEmpty)
              Text('No prices yet', style: theme.textTheme.titleLarge)
            else ...[
              Text(
                formats.money(portfolio.value, 'EUR'),
                style: theme.textTheme.headlineSmall,
              ),
              Text(
                [
                  formats.signedMoney(portfolio.profit, 'EUR'),
                  if (profitFraction != null)
                    formats.signedPercent(profitFraction),
                ].join(' · '),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: finance.forValue(portfolio.profit),
                ),
              ),
              const SizedBox(height: 2),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text:
                          'Invested ${formats.money(portfolio.invested, 'EUR')}',
                    ),
                    if (dayChange != null && session != null) ...[
                      const TextSpan(text: ' · '),
                      TextSpan(
                        text:
                            '${formats.signedPercent(dayChange)} '
                            '${formats.session(session, now: DateTime.now())}',
                        style: TextStyle(color: finance.forValue(dayChange)),
                      ),
                    ],
                  ],
                ),
                style: secondary,
              ),
            ],
            if (portfolio.missing.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Not counted: ${[for (final holding in portfolio.missing) '${holding.stock.ticker} (${holding.quote == null ? 'no price yet' : 'no € rate'})'].join(', ')}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
