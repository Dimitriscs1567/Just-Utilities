import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/cars/cars_math.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../shared/row_menu.dart';
import 'car_deletes.dart';

/// A car's fittings, newest first: each with its date, the set put on, the
/// km the car did that month before it (on the set it took off), and a ⋮
/// with Edit and Delete. Nothing without fittings.
class FittingsList extends ConsumerWidget {
  const FittingsList({required this.work, super.key});

  final CarWork work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (work.fittings.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final fittings = work.fittings.reversed.toList();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text('Fittings', style: theme.textTheme.titleSmall),
          ),
          for (final (index, fitting) in fittings.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            Padding(
              padding: const EdgeInsets.only(
                left: 16,
                top: 4,
                bottom: 4,
                right: 4,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${formats.date(fitting.date)} · '
                          '${work.tyreOf(fitting.tyreId)?.kind.label ?? 'tyres'} on',
                          style: theme.textTheme.bodyLarge,
                        ),
                        Text(
                          [
                            ?work.tyreOf(fitting.tyreId)?.name,
                            if (fitting.kmBefore > 0)
                              _before(
                                work.before(fitting)?.kind.label,
                                formats.km(fitting.kmBefore),
                                formats.longMonthName(
                                  YearMonth.of(fitting.date),
                                ),
                              ),
                          ].join(' · '),
                          style: secondary,
                        ),
                      ],
                    ),
                  ),
                  RowMenu(
                    tooltip: 'Fitting options',
                    onEdit: () => context.go(
                      '/cars/${work.car.id}/fittings/${fitting.id}',
                    ),
                    onDelete: () => deleteFitting(context, ref, fitting, work),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// "the summer tyres did 940 km of October before", or for tyres not added
/// here "940 km of October before, on other tyres".
String _before(String? kind, String km, String month) => kind == null
    ? '$km of $month before, on other tyres'
    : 'the $kind tyres did $km of $month before';
