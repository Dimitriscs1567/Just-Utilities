import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting.dart';
import '../../../../core/today.dart';
import '../../../../ui/components/confirm_dialog.dart';
import '../../domain/chart_spec.dart';
import '../../domain/projection.dart';
import '../../domain/projection_math.dart';
import '../../state/providers.dart';
import '../../state/stock_actions.dart';

enum _ProjectionAction { edit, delete }

/// The projections of a screen (the overall's on the overview, a stock's on
/// its page) with where each gets to, and Add.
class ProjectionsCard extends ConsumerWidget {
  const ProjectionsCard({
    required this.scope,
    required this.currency,
    this.ticker,
    super.key,
  });

  final ChartScope scope;
  final String currency;

  /// The stock's ticker on its page.
  final String? ticker;

  /// Where the projection routes of this screen start.
  String get _base => scope.isOverview
      ? '/stocks/projections'
      : '/stocks/${scope.stockId}/projections';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final projections = [
      for (final projection
          in ref.watch(projectionsProvider).value ?? const <Projection>[])
        if (projection.stockId == scope.stockId) projection,
    ];
    final base = ref.watch(projectionBaseProvider(scope)).value;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Projections',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => context.go('$_base/new'),
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
          if (projections.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                ticker == null
                    ? 'No projections yet.'
                    : 'No projections for $ticker yet.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final (index, projection) in projections.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            _ProjectionRow(
              projection: projection,
              base: base,
              currency: currency,
              onEdit: () => context.go('$_base/${projection.id}'),
              onDelete: () => _delete(context, ref, projection),
            ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Projection projection,
  ) async {
    final actions = ref.read(stockActionsProvider);
    final confirmed = await confirmDelete(
      context,
      title: 'Delete this projection?',
      message: projection.name,
    );
    if (confirmed) await actions.deleteProjection(projection);
  }
}

class _ProjectionRow extends ConsumerWidget {
  const _ProjectionRow({
    required this.projection,
    required this.base,
    required this.currency,
    required this.onEdit,
    required this.onDelete,
  });

  final Projection projection;
  final ProjectionBase? base;
  final String currency;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final base = this.base;
    final outcome = base == null
        ? const ProjectionOutcome.unavailable('No price yet')
        : project(projection, base, ref.watch(todayProvider));
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      title: Text(projection.name),
      subtitle: Text(
        methodSummary(projection, outcome.rate, formats, currency),
        style: secondary,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(switch (outcome.value) {
                final value? => formats.money(value, currency),
                null => outcome.problem ?? '—',
              }, style: theme.textTheme.titleSmall),
              Text(formats.date(projection.targetDate), style: secondary),
            ],
          ),
          PopupMenuButton<_ProjectionAction>(
            tooltip: 'Projection options',
            onSelected: (action) => switch (action) {
              _ProjectionAction.edit => onEdit(),
              _ProjectionAction.delete => onDelete(),
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: _ProjectionAction.edit,
                child: Text('Edit'),
              ),
              PopupMenuItem(
                value: _ProjectionAction.delete,
                child: Text(
                  'Delete',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Holding-time return · 15.28% a year · +€500 a month".
String methodSummary(
  Projection projection,
  double? rate,
  Formats formats,
  String currency,
) {
  final rateText = rate == null ? '' : ' · ${formats.rate(rate)} a year';
  final method = switch (projection.method) {
    GrowthMethod.holdingTime => 'Holding-time return$rateText',
    GrowthMethod.totalReturn => 'Total return as yearly$rateText',
    GrowthMethod.fixedRate =>
      'Fixed ${formats.rate(projection.fixedRate ?? 0)} a year',
  };
  return projection.monthly > 0
      ? '$method · +${formats.money(projection.monthly, currency)} a month'
      : method;
}
