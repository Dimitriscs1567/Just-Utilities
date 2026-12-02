import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/cars/cars_math.dart';
import '../../../providers/shared/formats_providers.dart';

/// The overview's totals: this year's km of every car, the latest month's
/// and a month on average, and what the cars cost in the totals' currency
/// (each at its purchase date's rate).
class CarsTotalsCard extends ConsumerWidget {
  const CarsTotalsCard({required this.figures, super.key});

  final CarsFigures figures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final totals = figures.totals;
    final km = totals.km;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final latest = km.latest;
    final average = km.averageIn(totals.year);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Driven in ${totals.year}', style: secondary),
            Text(
              formats.km(km.kmIn(totals.year)),
              style: theme.textTheme.headlineSmall,
            ),
            if (latest != null)
              Text(
                [
                  '${latest.year == totals.year ? formats.longMonthName(latest) : formats.longMonth(latest)} '
                      '${formats.km(km.latestKm)}',
                  if (average != null) '${formats.km(average)} a month',
                ].join(' · '),
                style: secondary,
              )
            else
              Text('No kilometers yet', style: secondary),
            Text(
              '${formats.count(totals.cars, 'car', 'cars')} · bought for '
              '${formats.wholeMoney(totals.cost, figures.currency.code)}',
              style: secondary,
            ),
          ],
        ),
      ),
    );
  }
}
