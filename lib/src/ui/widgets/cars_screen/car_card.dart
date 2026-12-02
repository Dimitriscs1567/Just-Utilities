import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/cars/cars_math.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import '../shared/plate_chip.dart';

/// A car on the overview: its name and plate, its km this year and since
/// its first month, and the tyres on it now. It opens the car's page.
class CarCard extends ConsumerWidget {
  const CarCard({required this.work, super.key});

  final CarWork work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final today = ref.watch(todayProvider);
    final car = work.car;
    final summary = work.summary;
    final first = summary.first;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final on = work.onAt(today);
    final since = on == null ? null : work.fittingsOf(on).lastOrNull?.date;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/cars/${car.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(car.name, style: theme.textTheme.titleMedium),
                  ),
                  const SizedBox(width: 8),
                  PlateChip(plate: car.plate),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                first == null
                    ? 'No kilometers yet'
                    : '${formats.km(summary.kmIn(today.year))} in '
                          '${today.year} · ${formats.km(summary.total)} '
                          'since ${formats.month(first)}',
                style: secondary,
              ),
              if (on != null) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Divider(height: 1),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${on.kind.title} · ${on.name}',
                        style: theme.textTheme.bodyMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(formats.km(work.tyreKm(on)), style: secondary),
                  ],
                ),
                if (since != null)
                  Text(
                    'On since ${formats.shortDate(since, today: today)}',
                    style: secondary,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
