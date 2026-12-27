import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/rent/rent_math.dart';
import '../../../providers/rent/rent_providers.dart';
import '../../../providers/shared/formats_providers.dart';
import '../shared/row_menu.dart';
import 'rent_deletes.dart';

/// The Rent tab's card: the rent a month from each change on, newest
/// first, each with a ⋮ (Edit and Delete), and last the first month's,
/// whose ⋮ edits the rent; under it the rent's own currency (the amounts
/// are in the chip's) and its last month.
class RentChangesCard extends ConsumerWidget {
  const RentChangesCard({required this.status, super.key});

  final RentStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final rent = status.rent;
    final code = rent.currency.code;
    final money = ref.watch(rentMoneyProvider(rent.currency));
    final path = '/rent/${rent.id}';
    final last = rent.lastMonth;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final changes = [
      for (final change in status.changes.reversed)
        if (change.month.isAfter(rent.firstMonth)) change,
    ];

    Widget row({
      required String title,
      String? subtitle,
      required double amount,
      required RowMenu menu,
    }) => Padding(
      padding: const EdgeInsets.only(left: 16, top: 4, bottom: 4, right: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodyLarge),
                if (subtitle != null) Text(subtitle, style: secondary),
              ],
            ),
          ),
          Text(money.amount(amount), style: theme.textTheme.bodyLarge),
          menu,
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Text(
                  'Rent per month',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              for (final change in changes) ...[
                row(
                  title: 'From ${formats.longMonth(change.month)}',
                  subtitle: last != null && change.month.isAfter(last)
                      ? 'After the last month'
                      : null,
                  amount: change.amount,
                  menu: RowMenu(
                    tooltip: 'Change options',
                    onEdit: () => context.go('$path/changes/${change.id}'),
                    onDelete: () =>
                        deleteRentChange(context, ref, change, status.work),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
              ],
              row(
                title: 'From ${formats.longMonth(rent.firstMonth)}',
                subtitle: 'The first month',
                amount: rent.amount,
                menu: RowMenu(
                  tooltip: 'First month options',
                  onEdit: () => context.go('$path/edit'),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          last == null
              ? 'Charged in $code · no last month, so a new month comes on '
                    'each 1st.'
              : 'Charged in $code · its last month is '
                    '${formats.longMonth(last)}.',
          style: secondary,
        ),
      ],
    );
  }
}
