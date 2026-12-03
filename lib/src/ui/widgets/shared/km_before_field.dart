import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/cars/cars_math.dart';
import '../../../models/cars/km.dart';
import '../../../models/cars/tyre_set.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';

/// "Km in October before": the km [work]'s car did in [month] before a
/// fitting, on [off] (the set it takes off; null for tyres not added here),
/// which count for that set; the rest of the month's go to the set put on,
/// of kind [putOn]. With the month's km known, it's at most what the
/// month's other fittings (all but [exceptFitting]) leave.
class KmBeforeField extends ConsumerWidget {
  const KmBeforeField({
    required this.controller,
    required this.work,
    required this.month,
    required this.off,
    required this.putOn,
    this.exceptFitting,
    super.key,
  });

  final TextEditingController controller;
  final CarWork work;
  final YearMonth month;
  final TyreSet? off;
  final TyreKind putOn;
  final int? exceptFitting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = ref.watch(formatsProvider);
    final name = formats.longMonthName(month);
    final off = this.off;
    final monthKm = work.entryOf(month)?.km;
    final others = sumKm([
      for (final fitting in work.fittingsIn(month))
        if (fitting.id != exceptFitting) fitting.kmBefore,
    ]);
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
      ],
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: 'Km in $name before',
        suffixText: 'km',
        helperMaxLines: 4,
        errorMaxLines: 3,
        helperText: off == null
            ? 'What the car did in $name before them, on tyres not added '
                  "here; it counts for no tyres. The rest of $name's km go "
                  'to the ${putOn.label} tyres.'
            : 'What the ${off.kind.label} tyres (${off.name}) did in $name '
                  "before the swap. The rest of $name's km go to the "
                  '${putOn.label} tyres.',
      ),
      validator: (text) {
        if (text == null || text.trim().isEmpty) {
          return 'Enter the km, 0 if none';
        }
        final km = parseKm(text);
        if (km == null) {
          return 'Enter a number with one decimal at most, like 940.5';
        }
        if (monthKm != null && km > roundKm(monthKm - others)) {
          return others == 0
              ? "$name has ${formats.km(monthKm)} in all; it can't be more."
              : '$name has ${formats.km(monthKm)}, ${formats.km(others)} of '
                    "them before its other fittings; this can't be more "
                    'than ${formats.km(roundKm(monthKm - others))}.';
        }
        return null;
      },
    );
  }
}
