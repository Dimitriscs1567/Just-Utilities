import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';

/// A form's month ("October 2026"); a tap opens a month picker that stops
/// at [first] and [last]. An optional month ([onCleared] given) can be
/// empty, saying [emptyText], and has a ✕ that empties it.
class MonthField extends ConsumerWidget {
  const MonthField({
    required this.month,
    required this.last,
    required this.onChanged,
    this.first,
    this.label = 'Month',
    this.helperText,
    this.errorText,
    this.onCleared,
    this.emptyText = '',
    super.key,
  });

  /// Null for an optional month that isn't picked.
  final YearMonth? month;

  /// The earliest month that can be picked; null for any.
  final YearMonth? first;

  /// The latest month that can be picked.
  final YearMonth last;
  final ValueChanged<YearMonth> onChanged;
  final String label;
  final String? helperText;

  /// Shown under the field, as a validator's message is.
  final String? errorText;

  /// Empties an optional month; null for one that's always there.
  final VoidCallback? onCleared;

  /// What an empty optional month says: "None".
  final String emptyText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = ref.watch(formatsProvider);
    final month = this.month;
    final onCleared = this.onCleared;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final picked = await showDialog<YearMonth>(
          context: context,
          builder: (context) => _MonthPicker(
            selected: month,
            year: (month ?? first ?? last).year,
            first: first,
            last: last,
          ),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_month_outlined),
          suffixIcon: month != null && onCleared != null
              ? IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.clear),
                  onPressed: onCleared,
                )
              : null,
          helperText: helperText,
          helperMaxLines: 3,
          errorText: errorText,
          errorMaxLines: 3,
        ),
        child: Text(month == null ? emptyText : formats.longMonth(month)),
      ),
    );
  }
}

/// A year with arrows to move it, and its twelve months; months before
/// [first] or after [last] can't be picked.
class _MonthPicker extends StatefulWidget {
  const _MonthPicker({
    required this.selected,
    required this.year,
    required this.first,
    required this.last,
  });

  final YearMonth? selected;

  /// The year it opens on.
  final int year;
  final YearMonth? first;
  final YearMonth last;

  @override
  State<_MonthPicker> createState() => _MonthPickerState();
}

class _MonthPickerState extends State<_MonthPicker> {
  late int _year = widget.year;

  static const _names = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final earliest = widget.first?.year ?? 1970;
    return AlertDialog(
      title: Row(
        children: [
          IconButton(
            tooltip: 'Previous year',
            icon: const Icon(Icons.chevron_left),
            onPressed: _year > earliest ? () => setState(() => _year--) : null,
          ),
          Expanded(child: Text('$_year', textAlign: TextAlign.center)),
          IconButton(
            tooltip: 'Next year',
            icon: const Icon(Icons.chevron_right),
            onPressed: _year < widget.last.year
                ? () => setState(() => _year++)
                : null,
          ),
        ],
      ),
      content: SizedBox(
        width: 280,
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2,
          children: [
            for (var month = 1; month <= 12; month++)
              _monthButton(YearMonth(_year, month)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _monthButton(YearMonth month) {
    final name = _names[month.month - 1];
    final first = widget.first;
    final enabled =
        !month.isAfter(widget.last) &&
        (first == null || !month.isBefore(first));
    void pick() => Navigator.pop(context, month);
    if (month == widget.selected) {
      return FilledButton(onPressed: pick, child: Text(name));
    }
    return TextButton(onPressed: enabled ? pick : null, child: Text(name));
  }
}
