import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/rent/rent_math.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../utils/formatting.dart';
import '../../theme/app_theme.dart';
import '../shared/paid_bar.dart';

/// How many unpaid months a card names; it counts the rest.
const _monthsShown = 3;

/// A rent on the overview, in its currency: what's unpaid (or paid ahead),
/// a paid bar, its unpaid months newest first with what's left of each, and
/// the months paid in full on one grey line. It opens the rent's page.
class RentCard extends ConsumerWidget {
  const RentCard({required this.status, super.key});

  final RentStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final finance = FinanceColors.of(context);
    final rent = status.rent;
    final code = rent.currency.code;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final (state, stateColor) = status.unpaid > 0
        ? (
            '${formats.amount(status.unpaid, code)} unpaid',
            theme.colorScheme.tertiary,
          )
        : status.ahead > 0
        ? (
            status.ended
                ? '${formats.amount(status.ahead, code)} overpaid'
                : '${formats.amount(status.ahead, code)} paid ahead',
            finance.gain,
          )
        : status.started
        ? ('Paid in full', finance.gain)
        : (
            'Starts ${formats.month(rent.firstMonth)}',
            theme.colorScheme.onSurfaceVariant,
          );
    final unpaid = status.unpaidMonths;
    final paidInFull = status.paidInFull;
    final last = rent.lastMonth;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/rent/${rent.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(rent.name, style: theme.textTheme.titleMedium),
                  ),
                  Text(
                    state,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: stateColor,
                    ),
                  ),
                ],
              ),
              if (status.started) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: PaidBar(
                    fraction: status.paidFraction,
                    full: status.unpaid == 0,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: Text(
                    [
                      '${formats.amount(status.paidOfDue, code)} of '
                          '${formats.amount(status.due, code)} paid',
                      if (last != null)
                        status.ended
                            ? 'ended ${formats.month(last)}'
                            : 'until ${formats.month(last)}',
                    ].join(' · '),
                    style: secondary,
                  ),
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '${formats.amount(status.monthRent, code)} a month from '
                    '${formats.longMonth(rent.firstMonth)}',
                    style: secondary,
                  ),
                ),
              for (final month in unpaid.take(_monthsShown)) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          formats.longMonth(month.month),
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                      Text(
                        '${formats.amount(month.left, code)} left',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.tertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (unpaid.length > _monthsShown) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    '${formats.count(unpaid.length - _monthsShown, 'more month', 'more months')} '
                    'unpaid, since ${formats.month(unpaid.last.month)}',
                    style: secondary,
                  ),
                ),
              ],
              if (paidInFull case (final first, final last)?) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'Paid in full: ${_monthRange(formats, first, last)}',
                    style: secondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "Sep 2025 – Oct 2026", or one month alone.
String _monthRange(Formats formats, YearMonth first, YearMonth last) =>
    first == last
    ? formats.month(first)
    : '${formats.month(first)} – ${formats.month(last)}';
