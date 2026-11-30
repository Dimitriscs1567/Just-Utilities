import 'package:material_ui/material_ui.dart';

import '../../../models/shared/chart_period.dart';

/// What [ChartsEditor] needs to show one chart.
class EditableChart {
  const EditableChart({
    required this.id,
    required this.title,
    required this.body,
    this.period,
  });

  /// The chart's uuid.
  final String id;
  final String title;

  /// Its period; null for a chart without one.
  final ChartPeriod? period;

  /// The chart itself.
  final Widget body;
}

/// A kind of chart that can be added, as the "Add a chart" sheet lists it.
class ChartChoice<K> {
  const ChartChoice({
    required this.kind,
    required this.title,
    required this.description,
  });

  final K kind;
  final String title;
  final String description;
}

/// Shows the "Add a chart" sheet with [choices]; the kind picked, or null
/// when it's closed.
Future<K?> pickChart<K>(BuildContext context, List<ChartChoice<K>> choices) =>
    showModalBottomSheet<K>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Add a chart',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final choice in choices)
              ListTile(
                title: Text(choice.title),
                subtitle: Text(choice.description),
                onTap: () => Navigator.pop(context, choice.kind),
              ),
          ],
        ),
      ),
    );

/// A screen's charts of type [C] under a "Charts" heading, each in a card
/// with its period menu. Edit turns them into a list to drag, remove from
/// and add to (kinds of type [K]), until Done. Every change hands the whole
/// new list to [onSave].
class ChartsEditor<C, K> extends StatefulWidget {
  const ChartsEditor({
    required this.charts,
    required this.describe,
    required this.choices,
    required this.create,
    required this.withPeriod,
    required this.onSave,
    super.key,
  });

  final List<C> charts;

  /// How a chart is shown.
  final EditableChart Function(C chart) describe;

  /// The kinds that can still be added (those the screen doesn't show).
  final List<ChartChoice<K>> choices;

  /// A new chart of a kind.
  final C Function(K kind) create;

  /// [chart] with another period.
  final C Function(C chart, ChartPeriod period) withPeriod;

  final void Function(List<C> charts) onSave;

  @override
  State<ChartsEditor<C, K>> createState() => _ChartsEditorState<C, K>();
}

class _ChartsEditorState<C, K> extends State<ChartsEditor<C, K>> {
  bool _editing = false;

  Future<void> _add() async {
    final kind = await pickChart(context, widget.choices);
    if (kind == null || !mounted) return;
    widget.onSave([...widget.charts, widget.create(kind)]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final charts = widget.charts;
    final shown = [for (final chart in charts) widget.describe(chart)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Charts', style: theme.textTheme.titleMedium)),
            TextButton(
              onPressed: () => setState(() => _editing = !_editing),
              child: Text(_editing ? 'Done' : 'Edit'),
            ),
          ],
        ),
        if (_editing) ...[
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            // [to] is already the index after removing the moved chart.
            onReorderItem: (from, to) {
              final reordered = [...charts];
              final moved = reordered.removeAt(from);
              reordered.insert(to, moved);
              widget.onSave(reordered);
            },
            children: [
              for (final (index, chart) in shown.indexed)
                Padding(
                  key: ValueKey(chart.id),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_indicator),
                      ),
                      title: Text(switch (chart.period) {
                        final period? => '${chart.title} · ${period.label}',
                        null => chart.title,
                      }),
                      trailing: IconButton(
                        tooltip: 'Remove ${chart.title}',
                        icon: Icon(Icons.close, color: theme.colorScheme.error),
                        onPressed: () =>
                            widget.onSave([...charts]..removeAt(index)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (widget.choices.isNotEmpty)
            OutlinedButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: const Text('Add chart'),
            ),
        ] else
          for (final (index, chart) in shown.indexed) ...[
            if (index > 0) const SizedBox(height: 12),
            _ChartCard(
              chart: chart,
              onPeriod: (period) {
                final changed = [...charts];
                changed[index] = widget.withPeriod(charts[index], period);
                widget.onSave(changed);
              },
            ),
          ],
      ],
    );
  }
}

/// A chart in a card: its title, its period (when it has one) and the
/// chart.
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.chart, required this.onPeriod});

  final EditableChart chart;
  final ValueChanged<ChartPeriod> onPeriod;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final period = chart.period;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(chart.title, style: theme.textTheme.titleSmall),
                ),
                if (period != null)
                  PopupMenuButton<ChartPeriod>(
                    tooltip: 'Period of ${chart.title}',
                    initialValue: period,
                    onSelected: onPeriod,
                    itemBuilder: (context) => [
                      for (final period in ChartPeriod.values)
                        PopupMenuItem(value: period, child: Text(period.label)),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            period.label,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Icon(
                            Icons.arrow_drop_down,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 40),
              ],
            ),
            const SizedBox(height: 4),
            chart.body,
          ],
        ),
      ),
    );
  }
}
