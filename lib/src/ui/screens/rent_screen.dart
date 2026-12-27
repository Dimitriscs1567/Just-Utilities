import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/rent/rent_chart.dart';
import '../../models/rent/rent_math.dart';
import '../../providers/rent/rent_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../widgets/rent_screen/rent_changes_card.dart';
import '../widgets/rent_screen/rent_deletes.dart';
import '../widgets/rent_screen/rent_months_list.dart';
import '../widgets/rent_screen/rent_payments_list.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/name_title.dart';
import '../widgets/shared/paid_bar.dart';
import '../widgets/shared/rates_note.dart';
import '../widgets/shared/rent_charts_section.dart';
import '../widgets/shared/rent_currency_chip.dart';

/// A rent page's tabs.
enum RentTab {
  months('Months'),
  payments('Payments'),
  rent('Rent');

  const RentTab(this.title);

  final String title;
}

enum _RentAction { edit, delete }

/// One rent: its Months tab (what's unpaid, its charts, its months by
/// year), its Payments tab (its payments by month) and its Rent tab (what
/// it costs a month from each change on), each with its own button. Its
/// money is in the chip's currency.
class RentScreen extends ConsumerStatefulWidget {
  const RentScreen({
    required this.rentId,
    this.initialTab = RentTab.months,
    super.key,
  });

  final int rentId;

  /// The tab it opens on (Payments under a payment's form, Rent under a
  /// change's, so closing the form leads back to it).
  final RentTab initialTab;

  @override
  ConsumerState<RentScreen> createState() => _RentScreenState();
}

class _RentScreenState extends ConsumerState<RentScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(
    length: RentTab.values.length,
    vsync: this,
    initialIndex: widget.initialTab.index,
  )..addListener(() => setState(() {}));

  /// The rent last shown, kept on screen while the page slides away after
  /// it was deleted.
  RentStatus? _shown;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final figures = ref.watch(rentFiguresProvider);
    var status = figures?.statusOf(widget.rentId);
    if (status != null) {
      _shown = status;
    } else if (!(ModalRoute.isCurrentOf(context) ?? true)) {
      status = _shown;
    }
    if (status == null) {
      if (figures == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      return Scaffold(
        appBar: AppBar(title: const Text('Rent')),
        body: EmptyState(
          icon: Icons.search_off,
          title: "This rent isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/rent'),
            child: const Text('Back to Rent'),
          ),
        ),
      );
    }

    final rent = status.rent;
    final money = ref.watch(rentMoneyProvider(rent.currency));
    final path = '/rent/${rent.id}';
    final tab = RentTab.values[_tabs.index];
    return Scaffold(
      appBar: AppBar(
        title: NameTitle(rent.name),
        actions: [
          const RentCurrencyChip(),
          PopupMenuButton<_RentAction>(
            tooltip: 'Rent options',
            onSelected: (action) => switch (action) {
              _RentAction.edit => context.go('$path/edit'),
              _RentAction.delete => _delete(status!),
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: _RentAction.edit, child: Text('Edit rent')),
              PopupMenuItem(
                value: _RentAction.delete,
                child: Text('Delete rent'),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: [for (final tab in RentTab.values) Tab(text: tab.title)],
        ),
      ),
      floatingActionButton: switch (tab) {
        RentTab.months || RentTab.payments => FloatingActionButton.extended(
          onPressed: () => context.go('$path/payments/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add payment'),
        ),
        RentTab.rent => FloatingActionButton.extended(
          onPressed: () => context.go('$path/changes/new'),
          icon: const Icon(Icons.add),
          label: const Text('Change rent'),
        ),
      },
      body: SafeArea(
        child: TabBarView(
          controller: _tabs,
          children: [
            _MonthsTab(status: status),
            _PaymentsTab(status: status),
            CenteredListView(
              bottomPadding: 96,
              children: [
                RatesNote(needed: money.needsRate, missing: money.waiting),
                RentChangesCard(status: status),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(RentStatus status) {
    final router = GoRouter.of(context);
    return deleteRent(context, ref, status, leave: () => router.go('/rent'));
  }
}

class _MonthsTab extends ConsumerWidget {
  const _MonthsTab({required this.status});

  final RentStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final rent = status.rent;
    final money = ref.watch(rentMoneyProvider(rent.currency));
    final scope = RentScope.rent(rent.id!);
    final charts = ref.watch(rentChartsProvider(scope)).value;
    final last = rent.lastMonth;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final monthRent = '${money.amount(status.monthRent)} a month';
    return CenteredListView(
      bottomPadding: 96,
      children: [
        RatesNote(needed: money.needsRate, missing: money.waiting),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Unpaid', style: secondary),
                Text(
                  money.amount(status.unpaid),
                  style: theme.textTheme.headlineSmall,
                ),
                Text(
                  !status.started
                      ? '$monthRent from ${formats.month(rent.firstMonth)}'
                      : last == null
                      ? '$monthRent · since ${formats.month(rent.firstMonth)}'
                      : '$monthRent · ${formats.month(rent.firstMonth)} – '
                            '${formats.month(last)}',
                  style: secondary,
                ),
                const SizedBox(height: 6),
                PaidBar(
                  fraction: status.paidFraction,
                  full: status.unpaid == 0 && status.due > 0,
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    '${money.amount(status.paidOfDue)} of '
                        '${money.amount(status.due)} paid',
                    if (status.ahead > 0)
                      status.ended
                          ? '${money.amount(status.ahead)} overpaid'
                          : '${money.amount(status.ahead)} paid ahead',
                  ].join(' · '),
                  style: secondary,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (charts != null && charts.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AddRentChartButton(scope: scope),
          ),
        RentChartsSection(scope: scope, currency: money.shown.code),
        const SizedBox(height: 16),
        RentMonthsList(status: status),
      ],
    );
  }
}

class _PaymentsTab extends ConsumerWidget {
  const _PaymentsTab({required this.status});

  final RentStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (status.payments.isEmpty) {
      return EmptyState(
        icon: Icons.payments_outlined,
        title: 'No payments yet',
        message:
            "Add what's paid for ${status.rent.name}; payments pay its months "
            'oldest first.',
      );
    }
    final money = ref.watch(rentMoneyProvider(status.rent.currency));
    return CenteredListView(
      bottomPadding: 96,
      children: [
        RatesNote(needed: money.needsRate, missing: money.waiting),
        RentPaymentsList(status: status),
      ],
    );
  }
}
