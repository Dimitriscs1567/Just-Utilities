import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/holdings.dart';
import '../../../providers/formats_providers.dart';
import '../../theme/app_theme.dart';

/// One stock on the overview: its name, value and profit.
class StockCard extends ConsumerWidget {
  const StockCard({required this.holding, required this.onTap, super.key});

  final StockHolding holding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final stock = holding.stock;
    final value = holding.value;
    final profit = holding.profitFraction;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(stock.ticker, style: theme.textTheme.titleMedium),
                    // A long name is shortened; exchange and currency stay.
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            stock.name,
                            style: secondary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          ' · ${stock.exchange} · ${stock.currency}',
                          style: secondary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (holding.shares == 0)
                    Text('No purchases yet', style: secondary)
                  else if (value == null)
                    Text('No price yet', style: secondary)
                  else ...[
                    Text(
                      formats.money(value, stock.currency),
                      style: theme.textTheme.titleSmall,
                    ),
                    if (profit != null)
                      Text(
                        formats.signedPercent(profit),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: FinanceColors.of(context).forValue(profit),
                        ),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
