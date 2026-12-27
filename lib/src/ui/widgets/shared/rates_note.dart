import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../providers/shared/ecb_rates.dart';
import '../../../providers/shared/exchange_rates_providers.dart';
import '../../../providers/shared/formats_providers.dart';
import 'refresh_status.dart';

/// When a page converts something into the currency on its utility's chip
/// ([needed]): the ECB rate it's converted at, or, while a rate is
/// [missing], that it's being fetched or why it isn't there, with "Try
/// again".
class RatesNote extends ConsumerWidget {
  const RatesNote({required this.needed, required this.missing, super.key});

  final bool needed;
  final bool missing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!needed) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final fetch = ref.watch(ecbRatesProvider);
    final rates = ref.watch(fxRatesProvider).value;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    if (!missing && rates != null) {
      final sek = rates.perEuro['SEK'];
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          'Converted at the ECB rate of ${formats.date(rates.date)}'
          '${sek == null ? '' : ': 1 € = ${formats.input(sek)} kr'}.',
          style: secondary,
        ),
      );
    }
    final failure = fetch.failure;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: failure == null
          ? Text("Fetching today's ECB rate…", style: secondary)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ProblemBanner(
                  lines: [
                    "Couldn't fetch today's ECB rate: $failure. Amounts in "
                        "the other currency can't be converted until it's "
                        'here.',
                  ],
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: fetch.fetching
                        ? null
                        : ref.read(ecbRatesProvider.notifier).retry,
                    child: const Text('Try again'),
                  ),
                ),
              ],
            ),
    );
  }
}
