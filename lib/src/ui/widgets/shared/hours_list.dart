import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/company_money.dart';
import '../../../models/projects/hours_entry.dart';
import '../../../models/projects/project.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../utils/formatting.dart';
import 'row_lock.dart';
import 'row_menu.dart';

/// A line of hours as a list shows it: with its project and what it costs
/// in its company's currency (null on a fixed-price project, whose hours
/// don't change its price).
class HoursLine {
  const HoursLine({
    required this.entry,
    required this.project,
    required this.cost,
  });

  final HoursEntry entry;
  final Project project;
  final double? cost;
}

/// Lines of hours by month, newest first: a card a month, headed by the
/// month with its hours and money, then its lines (what was worked on, its
/// date and, with [showProject], its project; its hours and money), each
/// with a ⋮ with Edit and Delete, or a lock when its project is archived.
class HoursList extends ConsumerWidget {
  const HoursList({
    required this.lines,
    required this.money,
    required this.onEdit,
    required this.onDelete,
    this.showProject = false,
    super.key,
  });

  final List<HoursLine> lines;

  /// How their company's money is shown.
  final CompanyMoney money;
  final ValueChanged<HoursLine> onEdit;
  final ValueChanged<HoursLine> onDelete;

  /// Whether a line names its project (a company's list).
  final bool showProject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = ref.watch(formatsProvider);
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final sorted = [...lines]
      ..sort((a, b) {
        final byDate = b.entry.date.compareTo(a.entry.date);
        return byDate != 0 ? byDate : (b.entry.id ?? 0) - (a.entry.id ?? 0);
      });
    final months = <YearMonth, List<HoursLine>>{};
    for (final line in sorted) {
      months.putIfAbsent(YearMonth.of(line.entry.date), () => []).add(line);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: month, value: lines) in months.entries) ...[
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
                        child: Text(
                          formats.longMonth(month),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      Text(_total(formats, lines), style: secondary),
                    ],
                  ),
                ),
                for (final (index, line) in lines.indexed) ...[
                  if (index > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  _HoursRow(
                    line: line,
                    money: money,
                    showProject: showProject,
                    onEdit: () => onEdit(line),
                    onDelete: () => onDelete(line),
                  ),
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

  /// "22 h · €1,100"; only the hours when none of them costs anything
  /// (fixed prices).
  String _total(Formats formats, List<HoursLine> lines) {
    var hours = 0.0;
    double? costs;
    for (final line in lines) {
      hours += line.entry.hours;
      if (line.cost case final cost?) costs = (costs ?? 0) + cost;
    }
    return [
      formats.hours(hours),
      if (costs != null) money.amount(costs),
    ].join(' · ');
  }
}

class _HoursRow extends ConsumerWidget {
  const _HoursRow({
    required this.line,
    required this.money,
    required this.showProject,
    required this.onEdit,
    required this.onDelete,
  });

  final HoursLine line;
  final CompanyMoney money;
  final bool showProject;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final entry = line.entry;
    // "27 Nov": the month's card has the year in its heading.
    final day = formats.dayMonth(entry.date);
    return Padding(
      padding: const EdgeInsets.only(left: 16, top: 6, bottom: 6, right: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.task.isEmpty ? 'Hours' : entry.task,
                  style: theme.textTheme.bodyLarge,
                ),
                Text(
                  showProject ? '$day · ${line.project.name}' : day,
                  style: secondary,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formats.hours(entry.hours),
                style: theme.textTheme.bodyLarge,
              ),
              if (line.cost case final cost?)
                Text(money.amount(cost), style: secondary),
            ],
          ),
          if (line.project.isArchived)
            RowLock(
              reason:
                  "${line.project.name} is archived, so its hours can't be "
                  'changed',
            )
          else
            RowMenu(
              tooltip: 'Hours options',
              onEdit: onEdit,
              onDelete: onDelete,
            ),
        ],
      ),
    );
  }
}
