import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/finances/balance.dart';
import '../../../models/finances/finances_math.dart';
import '../../../models/finances/salary.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../theme/app_theme.dart';

enum _RowAction { edit, delete }

/// One month's balance and what the month saved, in the totals' currency,
/// with a menu with Edit and Delete. Under the month: its other savings
/// ("3 000 kr elsewhere") and a one-off's note; a one-off month is tagged
/// and tinted. While the balance can't be converted (no rate yet), its
/// amounts are as typed and what the month saved isn't shown.
class BalanceRow extends ConsumerWidget {
  const BalanceRow({
    required this.balance,
    required this.converted,
    required this.currency,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final Balance balance;

  /// [balance] in [currency], with what its month saved (its balance's
  /// change plus its other savings; none for the first balance); null while
  /// it can't be converted.
  final SavingsMonth? converted;

  /// The totals' currency.
  final String currency;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final converted = this.converted;
    final code = converted == null ? balance.currency.code : currency;
    final saved = converted?.saved;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final details = [
      if (balance.oneOff && balance.note.isNotEmpty) balance.note,
      if (balance.otherSavings > 0)
        '${formats.wholeMoney(converted?.otherSavings ?? balance.otherSavings, code)} '
            'elsewhere',
    ];
    return _EntryRow(
      tinted: balance.oneOff,
      title: Row(
        children: [
          Text(formats.month(balance.month)),
          if (balance.oneOff) ...[const SizedBox(width: 8), const _OneOffTag()],
        ],
      ),
      subtitle: details.isEmpty
          ? null
          : Text(details.join(' · '), style: secondary),
      amount: formats.wholeMoney(converted?.amount ?? balance.amount, code),
      detail: saved == null
          ? null
          : Text(
              formats.signedWholeMoney(saved, currency),
              style: theme.textTheme.bodySmall?.copyWith(
                color: balance.oneOff
                    ? theme.colorScheme.onSurfaceVariant
                    : FinanceColors.of(context).forValue(saved),
              ),
            ),
      menuTooltip: 'Balance options',
      onEdit: onEdit,
      onDelete: onDelete,
    );
  }
}

/// One month's salary in the totals' currency: net, and under it gross and
/// the tax %, with a menu with Edit and Delete. While it can't be converted
/// (no rate yet), it's as typed.
class SalaryRow extends ConsumerWidget {
  const SalaryRow({
    required this.salary,
    required this.converted,
    required this.currency,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final Salary salary;

  /// [salary] in [currency]; null while it can't be converted.
  final SalaryMonth? converted;

  /// The totals' currency.
  final String currency;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final converted = this.converted;
    final code = converted == null ? salary.currency.code : currency;
    return _EntryRow(
      title: Text(formats.month(salary.month)),
      amount: '${formats.wholeMoney(converted?.net ?? salary.net, code)} net',
      detail: Text(
        '${formats.wholeMoney(converted?.gross ?? salary.gross, code)} '
        'gross · ${formats.shortPercent(salary.taxFraction)}',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      menuTooltip: 'Salary options',
      onEdit: onEdit,
      onDelete: onDelete,
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.title,
    required this.amount,
    required this.menuTooltip,
    required this.onEdit,
    required this.onDelete,
    this.subtitle,
    this.detail,
    this.tinted = false,
  });

  final Widget title;
  final Widget? subtitle;
  final String amount;
  final Widget? detail;
  final String menuTooltip;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = Padding(
      padding: const EdgeInsets.only(left: 16, top: 6, bottom: 6, right: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DefaultTextStyle.merge(
                  style: theme.textTheme.bodyLarge,
                  child: title,
                ),
                ?subtitle,
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(amount, style: theme.textTheme.bodyLarge),
              ?detail,
            ],
          ),
          PopupMenuButton<_RowAction>(
            tooltip: menuTooltip,
            onSelected: (action) => switch (action) {
              _RowAction.edit => onEdit(),
              _RowAction.delete => onDelete(),
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: _RowAction.edit, child: Text('Edit')),
              PopupMenuItem(
                value: _RowAction.delete,
                child: Text(
                  'Delete',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (!tinted) return row;
    return ColoredBox(
      color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.45),
      child: row,
    );
  }
}

class _OneOffTag extends StatelessWidget {
  const _OneOffTag();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        child: Text(
          'one-off',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onTertiaryContainer,
          ),
        ),
      ),
    );
  }
}
