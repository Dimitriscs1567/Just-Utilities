import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/local_date.dart';
import '../../../providers/shared/formats_providers.dart';

/// A form's date ("25 Nov 2026"); tapping it opens the date picker, which
/// stops at [first] and [last]. An optional date ([onCleared] given) can be
/// empty, saying [emptyText], and has a ✕ that empties it.
class DateField extends ConsumerWidget {
  const DateField({
    required this.label,
    required this.date,
    required this.last,
    required this.onChanged,
    this.first,
    this.helperText,
    this.errorText,
    this.onCleared,
    this.emptyText = '',
    super.key,
  });

  final String label;

  /// Null for an optional date that isn't picked.
  final LocalDate? date;

  /// The earliest date that can be picked; null for any.
  final LocalDate? first;
  final LocalDate last;
  final ValueChanged<LocalDate> onChanged;
  final String? helperText;

  /// Shown under the field, as a validator's message is.
  final String? errorText;

  /// Empties an optional date; null for one that's always there.
  final VoidCallback? onCleared;

  /// What an empty optional date says: "Not fitted yet".
  final String emptyText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = ref.watch(formatsProvider);
    final date = this.date;
    final onCleared = this.onCleared;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final earliest = first ?? const LocalDate(1970, 1, 1);
        var shown = date ?? last;
        if (shown.isAfter(last)) shown = last;
        if (shown.isBefore(earliest)) shown = earliest;
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime(shown.year, shown.month, shown.day),
          firstDate: DateTime(earliest.year, earliest.month, earliest.day),
          lastDate: DateTime(last.year, last.month, last.day),
        );
        if (picked != null) onChanged(LocalDate.fromDateTime(picked));
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          helperMaxLines: 3,
          errorText: errorText,
          errorMaxLines: 3,
          prefixIcon: const Icon(Icons.calendar_today_outlined),
          suffixIcon: date != null && onCleared != null
              ? IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.clear),
                  onPressed: onCleared,
                )
              : null,
        ),
        child: Text(date == null ? emptyText : formats.date(date)),
      ),
    );
  }
}
