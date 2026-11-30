import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/stocks/holdings.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../theme/app_theme.dart';

enum _PurchaseAction { edit, delete }

/// One purchase: its date and profit, what was paid for how many shares,
/// and a menu with Edit and Delete.
class PurchaseRow extends ConsumerWidget {
  const PurchaseRow({
    required this.result,
    required this.currency,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final PurchaseResult result;
  final String currency;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final purchase = result.purchase;
    final profit = result.profitFraction;
    final split = result.shares != purchase.shares;

    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      title: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: formats.date(purchase.date)),
            if (profit != null) ...[
              const TextSpan(text: ' · '),
              TextSpan(
                text: formats.signedPercent(profit),
                style: TextStyle(
                  color: FinanceColors.of(context).forValue(profit),
                ),
              ),
            ],
          ],
        ),
      ),
      subtitle: Text(
        '${formats.money(purchase.amount, currency)} · '
        '${formats.shares(purchase.shares)} at '
        '${formats.money(purchase.price, currency)}'
        '${split ? ' · ${formats.shares(result.shares)} after splits' : ''}',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: PopupMenuButton<_PurchaseAction>(
        tooltip: 'Purchase options',
        onSelected: (action) => switch (action) {
          _PurchaseAction.edit => onEdit(),
          _PurchaseAction.delete => onDelete(),
        },
        itemBuilder: (context) => [
          const PopupMenuItem(value: _PurchaseAction.edit, child: Text('Edit')),
          PopupMenuItem(
            value: _PurchaseAction.delete,
            child: Text(
              'Delete',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}
