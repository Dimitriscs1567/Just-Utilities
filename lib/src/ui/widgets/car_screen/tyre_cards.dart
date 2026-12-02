import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/cars/cars_math.dart';
import '../../../models/cars/tyre_set.dart';
import '../../../models/shared/local_date.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import '../../../utils/formatting.dart';
import '../shared/row_menu.dart';
import '../shared/tyre_charts.dart' show tyreColor;
import 'car_deletes.dart';

/// Whether [tyre] is on the car on [today], and since when; or since when
/// it's off; or that it hasn't been fitted.
({bool on, LocalDate? since}) _state(
  CarWork work,
  TyreSet tyre,
  LocalDate today,
) {
  if (work.onAt(today)?.id == tyre.id) {
    return (on: true, since: work.fittingsOf(tyre).lastOrNull?.date);
  }
  final last = work.stintsOf(tyre).lastOrNull;
  return (on: false, since: last?.to?.addDays(1));
}

/// The set on the car now: since when, its kind and dimension, its km and
/// this season's; or that none is.
class OnTheCarCard extends ConsumerWidget {
  const OnTheCarCard({required this.work, super.key});

  final CarWork work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final today = ref.watch(todayProvider);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final on = work.onAt(today);
    final since = on == null ? null : work.fittingsOf(on).lastOrNull?.date;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: on == null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    work.tyres.isEmpty ? 'No tyres yet' : 'No tyres on the car',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    work.tyres.isEmpty
                        ? 'Add its summer, winter or all-year tyres; the '
                              'km of the months they are on count for them.'
                        : 'Fit a set to have the km count for it.',
                    style: secondary,
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (since != null)
                    Text(
                      'On the car since '
                      '${formats.shortDate(since, today: today)}',
                      style: secondary,
                    ),
                  Text(on.name, style: theme.textTheme.titleLarge),
                  Text(
                    [
                      on.kind.title,
                      on.dimension,
                      '${formats.km(work.tyreKm(on))}, '
                          '${formats.km(work.seasonKm(on))} this season',
                    ].join(' · '),
                    style: secondary,
                  ),
                ],
              ),
      ),
    );
  }
}

enum _TyreAction { edit, replace, delete }

/// A kind's card: its current set (name, km, dimension, what it had done
/// before, and whether it's on) with a ⋮ to edit it, replace it with new
/// tyres or delete it; or "Add tyres" without one.
class TyreKindCard extends ConsumerWidget {
  const TyreKindCard({required this.work, required this.kind, super.key});

  final CarWork work;
  final TyreKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final today = ref.watch(todayProvider);
    final path = '/cars/${work.car.id}';
    final tyre = work.current[kind];
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (tyre == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(kind.title, style: theme.textTheme.titleSmall),
              ),
              TextButton.icon(
                onPressed: () => context.go('$path/tyres/new/${kind.name}'),
                icon: const Icon(Icons.add),
                label: Text('Add ${kind.label} tyres'),
              ),
            ],
          ),
        ),
      );
    }
    final state = _state(work, tyre, today);
    final since = state.since;
    final status = state.on
        ? (since == null
              ? 'On'
              : 'On since ${formats.shortDate(since, today: today)}')
        : since == null
        ? 'Not fitted yet'
        : 'Off since ${formats.shortDate(since, today: today)}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.circle,
                  size: 10,
                  color: tyreColor(theme.colorScheme, kind),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(kind.title, style: theme.textTheme.titleSmall),
                ),
                Text(
                  status,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: state.on
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                PopupMenuButton<_TyreAction>(
                  tooltip: '${kind.title} tyre options',
                  onSelected: (action) => switch (action) {
                    _TyreAction.edit => context.go('$path/tyres/${tyre.id}'),
                    _TyreAction.replace => context.go(
                      '$path/tyres/new/${kind.name}',
                    ),
                    _TyreAction.delete => deleteTyre(context, ref, tyre, work),
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: _TyreAction.edit,
                      child: Text('Edit'),
                    ),
                    PopupMenuItem(
                      value: _TyreAction.replace,
                      child: Text('New ${kind.label} tyres'),
                    ),
                    PopupMenuItem(
                      value: _TyreAction.delete,
                      child: Text(
                        'Delete',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(tyre.name, style: theme.textTheme.bodyLarge),
                  ),
                  Text(
                    formats.km(work.tyreKm(tyre)),
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
            Text(
              [
                tyre.dimension,
                if (tyre.earlierKm > 0) '${formats.km(tyre.earlierKm)} before',
              ].join(' · '),
              style: secondary,
            ),
          ],
        ),
      ),
    );
  }
}

/// The sets that aren't current, the latest used first: each with its
/// kind, when it was on, what it had done before, its km and a ⋮ with Edit
/// and Delete.
class PastTyresCard extends ConsumerWidget {
  const PastTyresCard({required this.work, super.key});

  final CarWork work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final today = ref.watch(todayProvider);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final past = work.past;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text('Past tyres', style: theme.textTheme.titleSmall),
          ),
          for (final (index, tyre) in past.indexed) ...[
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
                        Text(tyre.name, style: theme.textTheme.bodyLarge),
                        Text(
                          [
                            tyre.kind.title,
                            _span(formats, work, tyre, today),
                            if (tyre.earlierKm > 0)
                              '${formats.km(tyre.earlierKm)} before',
                          ].join(' · '),
                          style: secondary,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formats.km(work.tyreKm(tyre)),
                    style: theme.textTheme.bodyMedium,
                  ),
                  RowMenu(
                    tooltip: 'Past tyre options',
                    onEdit: () =>
                        context.go('/cars/${work.car.id}/tyres/${tyre.id}'),
                    onDelete: () => deleteTyre(context, ref, tyre, work),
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

/// When a set was on: "Mar 2024 – Apr 2025", "On now", or "Never fitted".
String _span(Formats formats, CarWork work, TyreSet tyre, LocalDate today) {
  final stints = work.stintsOf(tyre);
  if (stints.isEmpty) return 'Never fitted';
  final last = stints.last.to;
  if (last == null) return 'On now';
  final from = formats.monthYear(stints.first.from);
  final to = formats.monthYear(last);
  return from == to ? from : '$from – $to';
}
