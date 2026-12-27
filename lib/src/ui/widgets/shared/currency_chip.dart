import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/finance_currency.dart';
import '../../../providers/shared/formats_providers.dart';

/// The app bar's "SEK ▾": the currency a utility [shows] its totals and
/// charts, or all its amounts, in ([current]). Everything is saved in the
/// currency it was typed in; the other one is converted at an ECB rate
/// (today's, or for a car's cost the rate of its purchase date, saved with
/// it).
class CurrencyChip extends ConsumerWidget {
  const CurrencyChip({
    required this.current,
    required this.onSelected,
    this.shows = 'totals',
    super.key,
  });

  final FinanceCurrency current;
  final ValueChanged<FinanceCurrency> onSelected;

  /// What it's the currency of: "Show totals in".
  final String shows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final formats = ref.watch(formatsProvider);
    return PopupMenuButton<FinanceCurrency>(
      tooltip: 'Currency of the $shows',
      initialValue: current,
      onSelected: onSelected,
      itemBuilder: (context) => [
        PopupMenuItem<FinanceCurrency>(
          enabled: false,
          height: 32,
          child: Text('Show $shows in', style: theme.textTheme.bodySmall),
        ),
        for (final currency in FinanceCurrency.values)
          PopupMenuItem(
            value: currency,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${currency.code} (${formats.currencySymbol(currency.code)})',
                  ),
                ),
                if (currency == current)
                  Icon(Icons.check, size: 18, color: scheme.primary),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.only(
              left: 12,
              right: 6,
              top: 4,
              bottom: 4,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  current.code,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                Icon(
                  Icons.arrow_drop_down,
                  size: 20,
                  color: scheme.onPrimaryContainer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
