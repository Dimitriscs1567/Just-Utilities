import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/cars/car_km.dart';
import '../../../models/cars/cars_math.dart';
import '../../../models/cars/km.dart';
import '../../../providers/shared/formats_providers.dart';
import '../shared/row_menu.dart';
import 'car_deletes.dart';

/// A car's months of km by year, newest first: a card a year headed by the
/// year and its km, then each month with its km, how its km were shared
/// when its tyres changed in it, and a ⋮ with Edit and Delete.
class KmMonthsList extends ConsumerWidget {
  const KmMonthsList({required this.work, super.key});

  final CarWork work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (work.km.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('No kilometers yet', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Add the km ${work.car.name} does each month; they count '
                'for the tyres on it then.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final years = <int, List<CarKm>>{};
    for (final entry in work.km.reversed) {
      years.putIfAbsent(entry.month.year, () => []).add(entry);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: year, value: entries) in years.entries) ...[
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
                        formats.km(
                          sumKm([for (final entry in entries) entry.km]),
                        ),
                        style: secondary,
                      ),
                    ],
                  ),
                ),
                for (final (index, entry) in entries.indexed) ...[
                  if (index > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  _MonthRow(work: work, entry: entry),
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

class _MonthRow extends ConsumerWidget {
  const _MonthRow({required this.work, required this.entry});

  final CarWork work;
  final CarKm entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final shares = work.sharesOf(entry.month);
    return Padding(
      padding: const EdgeInsets.only(left: 16, top: 4, bottom: 4, right: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formats.longMonthName(entry.month),
                  style: theme.textTheme.bodyLarge,
                ),
                if (shares.length > 1)
                  Text(
                    sharesLine(formats, shares),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          Text(formats.km(entry.km), style: theme.textTheme.bodyMedium),
          RowMenu(
            tooltip: 'Month options',
            onEdit: () => context.go('/cars/${work.car.id}/km/${entry.id}'),
            onDelete: () => deleteKm(context, ref, entry),
          ),
        ],
      ),
    );
  }
}
