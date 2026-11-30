import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/stocks/holdings.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/stocks/price_refresh.dart';
import '../../../utils/formatting.dart';

/// "Prices updated today 09:14" (or "Updating prices…"), and a banner for
/// whatever failed in the last refresh of [holdings]' symbols.
class RefreshStatus extends ConsumerWidget {
  const RefreshStatus({required this.holdings, super.key});

  final List<StockHolding> holdings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final refresh = ref.watch(priceRefreshProvider);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    final now = DateTime.now();

    DateTime? updated;
    for (final holding in holdings) {
      final fetched = holding.quote?.fetchedAt;
      if (fetched != null && (updated == null || fetched.isAfter(updated))) {
        updated = fetched;
      }
    }
    final status = refresh.running
        ? 'Updating prices…'
        : updated == null
        ? 'No prices yet'
        : 'Prices updated ${formats.when(updated, now: now, use24h: use24h)}';

    final problems = [
      for (final MapEntry(key: key, value: message) in refresh.failures.entries)
        switch (key) {
          PriceRefreshState.ratesKey =>
            "Couldn't update the ECB rates: $message.",
          PriceRefreshState.pricesKey => '$message.',
          _ => _symbolProblem(key, message, formats, now, use24h),
        },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (refresh.running) ...[
              const SizedBox.square(
                dimension: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              status,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        if (problems.isNotEmpty) ...[
          const SizedBox(height: 8),
          ProblemBanner(lines: problems),
        ],
      ],
    );
  }

  String _symbolProblem(
    String symbol,
    String message,
    Formats formats,
    DateTime now,
    bool use24h,
  ) {
    final quote = holdings
        .where((holding) => holding.stock.symbol == symbol)
        .firstOrNull
        ?.quote;
    final since = quote == null
        ? ''
        : ' Prices from '
              '${formats.when(quote.marketTime, now: now, use24h: use24h)}.';
    return "Couldn't update $symbol: $message.$since";
  }
}

/// A red banner with one line per problem.
class ProblemBanner extends StatelessWidget {
  const ProblemBanner({required this.lines, super.key});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onErrorContainer;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                lines.join('\n'),
                style: theme.textTheme.bodySmall?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
