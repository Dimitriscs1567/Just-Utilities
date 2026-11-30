import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/local_date.dart';
import '../../../providers/shared/formats_providers.dart';

/// A form's date ("25 Nov 2026"); tapping it opens the date picker, which
/// stops at [last].
class DateField extends ConsumerWidget {
  const DateField({
    required this.label,
    required this.date,
    required this.last,
    required this.onChanged,
    this.helperText,
    super.key,
  });

  final String label;
  final LocalDate date;
  final LocalDate last;
  final ValueChanged<LocalDate> onChanged;
  final String? helperText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = ref.watch(formatsProvider);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final shown = date.isAfter(last) ? last : date;
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime(shown.year, shown.month, shown.day),
          firstDate: DateTime(1970),
          lastDate: DateTime(last.year, last.month, last.day),
        );
        if (picked != null) onChanged(LocalDate.fromDateTime(picked));
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          helperMaxLines: 2,
          prefixIcon: const Icon(Icons.calendar_today_outlined),
        ),
        child: Text(formats.date(date)),
      ),
    );
  }
}
