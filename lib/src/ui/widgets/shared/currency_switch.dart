import 'package:material_ui/material_ui.dart';

import '../../../models/shared/finance_currency.dart';

/// SEK | EUR: the currency a form's amounts are in; it can't be changed
/// while not [enabled].
class CurrencySwitch extends StatelessWidget {
  const CurrencySwitch({
    required this.currency,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final FinanceCurrency currency;
  final ValueChanged<FinanceCurrency> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => SegmentedButton<FinanceCurrency>(
    showSelectedIcon: false,
    segments: [
      for (final currency in FinanceCurrency.values)
        ButtonSegment(value: currency, label: Text(currency.code)),
    ],
    selected: {currency},
    onSelectionChanged: enabled
        ? (selected) => onChanged(selected.single)
        : null,
  );
}
