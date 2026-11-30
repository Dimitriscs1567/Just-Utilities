import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';

/// A form's month ("October 2026"); a tap opens a month picker that stops
/// at [last].
class MonthField extends ConsumerWidget {
  const MonthField({
    required this.month,
    required this.last,
    required this.onChanged,
    this.errorText,
    super.key,
  });

  final YearMonth month;

  /// The latest month that can be picked.
  final YearMonth last;
  final ValueChanged<YearMonth> onChanged;

  /// Shown under the field, as a validator's message is.
  final String? errorText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = ref.watch(formatsProvider);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final picked = await showDialog<YearMonth>(
          context: context,
          builder: (context) => _MonthPicker(initial: month, last: last),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Month',
          prefixIcon: const Icon(Icons.calendar_month_outlined),
          errorText: errorText,
          errorMaxLines: 3,
        ),
        child: Text(formats.longMonth(month)),
      ),
    );
  }
}

/// A year with arrows to move it, and its twelve months; months after
/// [last] can't be picked.
class _MonthPicker extends StatefulWidget {
  const _MonthPicker({required this.initial, required this.last});

  final YearMonth initial;
  final YearMonth last;

  @override
  State<_MonthPicker> createState() => _MonthPickerState();
}

class _MonthPickerState extends State<_MonthPicker> {
  late int _year = widget.initial.year;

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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AlertDialog(
      title: Row(
        children: [
          IconButton(
            tooltip: 'Previous year',
            icon: const Icon(Icons.chevron_left),
            onPressed: _year > 1970 ? () => setState(() => _year--) : null,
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
              _monthButton(YearMonth(_year, month), scheme),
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

  Widget _monthButton(YearMonth month, ColorScheme scheme) {
    final name = _names[month.month - 1];
    final enabled = !month.isAfter(widget.last);
    void pick() => Navigator.pop(context, month);
    if (month == widget.initial) {
      return FilledButton(onPressed: pick, child: Text(name));
    }
    return TextButton(onPressed: enabled ? pick : null, child: Text(name));
  }
}
