import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/finance_currency.dart';
import '../../../providers/finance_actions.dart';
import '../../../providers/finances_providers.dart';
import '../../../providers/formats_providers.dart';

/// The app bar's "SEK ▾": the currency the totals and charts are in. Every
/// amount keeps the currency it was typed in; the other one is converted at
/// today's ECB rate.
class CurrencyChip extends ConsumerWidget {
  const CurrencyChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final formats = ref.watch(formatsProvider);
    final current = ref.watch(financesCurrencyProvider);
    return PopupMenuButton<FinanceCurrency>(
      tooltip: 'Currency of the totals',
      initialValue: current,
      onSelected: (currency) =>
          ref.read(financeActionsProvider).setCurrency(currency),
      itemBuilder: (context) => [
        PopupMenuItem<FinanceCurrency>(
          enabled: false,
          height: 32,
          child: Text('Show totals in', style: theme.textTheme.bodySmall),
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
