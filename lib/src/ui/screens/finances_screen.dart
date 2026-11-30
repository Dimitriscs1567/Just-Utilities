import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/balance.dart';
import '../../models/finance_chart.dart';
import '../../models/finances_math.dart';
import '../../models/salary.dart';
import '../../providers/exchange_rates_providers.dart';
import '../../providers/finance_actions.dart';
import '../../providers/finances_providers.dart';
import '../../providers/finances_rates.dart';
import '../../providers/formats_providers.dart';
import '../widgets/finances_screen/currency_chip.dart';
import '../widgets/finances_screen/entry_rows.dart';
import '../widgets/finances_screen/finance_charts_section.dart';
import '../widgets/finances_screen/salary_card.dart';
import '../widgets/finances_screen/savings_card.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/refresh_status.dart';

/// Finances: the Savings tab (month-end balances) and the Salary tab, each
/// with its card, charts and list; the totals' currency is on the app
/// bar's chip.
class FinancesScreen extends ConsumerStatefulWidget {
  const FinancesScreen({this.initialTab = FinancesTab.savings, super.key});

  /// The tab it opens on (Salary under a salary's form, so closing the form
  /// leads back to it).
  final FinancesTab initialTab;

  @override
  ConsumerState<FinancesScreen> createState() => _FinancesScreenState();
}

class _FinancesScreenState extends ConsumerState<FinancesScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(
    length: FinancesTab.values.length,
    vsync: this,
    initialIndex: widget.initialTab.index,
  )..addListener(() => setState(() {}));

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final figures = ref.watch(financesFiguresProvider);
    final savings = FinancesTab.values[_tabs.index] == FinancesTab.savings;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Finances'),
        actions: const [CurrencyChip()],
        bottom: TabBar(
          controller: _tabs,
          tabs: [for (final tab in FinancesTab.values) Tab(text: tab.title)],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go(
          savings ? '/finances/balances/new' : '/finances/salaries/new',
        ),
        icon: const Icon(Icons.add),
        label: Text(savings ? 'Add balance' : 'Add salary'),
      ),
      body: SafeArea(
        child: figures == null
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabs,
                children: [
                  _SavingsTab(figures: figures),
                  _SalaryTab(figures: figures),
                ],
              ),
      ),
    );
  }
}

class _SavingsTab extends ConsumerWidget {
  const _SavingsTab({required this.figures});

  final FinancesFigures figures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (figures.balances.isEmpty) {
      return EmptyState(
        icon: Icons.savings_outlined,
        title: 'Add your first balance',
        message:
            "At the end of each month, add what's in your bank account to "
            'see what each month and year saved.',
        action: FilledButton(
          onPressed: () => context.go('/finances/balances/new'),
          child: const Text('Add balance'),
        ),
      );
    }
    final months = figures.savings;
    final summary = months == null
        ? null
        : SavingsSummary.of(months, figures.netPay);
    // Each balance in the totals' currency (none while a rate is missing).
    final converted = {
      for (final month in months ?? const <SavingsMonth>[])
        month.balance.id: month,
    };
    final currency = figures.currency.code;
    final newestFirst = figures.balances.reversed.toList();
    return CenteredListView(
      bottomPadding: 96,
      children: [
        _RatesNote(figures: figures),
        if (summary != null) SavingsCard(summary: summary, currency: currency),
        const SizedBox(height: 16),
        FinanceChartsSection(tab: FinancesTab.savings, figures: figures),
        const SizedBox(height: 16),
        _EntriesCard(
          title: 'Balances · ${newestFirst.length}',
          children: [
            for (final balance in newestFirst)
              BalanceRow(
                balance: balance,
                converted: converted[balance.id],
                currency: currency,
                onEdit: () => context.go('/finances/balances/${balance.id}'),
                onDelete: () =>
                    _delete(context, ref, balance, converted[balance.id]),
              ),
          ],
        ),
      ],
    );
  }

  /// Asks, naming the balance as its row shows it ([converted]: in the
  /// totals' currency), then deletes it.
  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Balance balance,
    SavingsMonth? converted,
  ) async {
    final formats = ref.read(formatsProvider);
    final actions = ref.read(financeActionsProvider);
    final currency = converted == null
        ? balance.currency.code
        : figures.currency.code;
    final other = converted?.otherSavings ?? balance.otherSavings;
    final elsewhere = balance.otherSavings > 0
        ? ' · ${formats.wholeMoney(other, currency)} elsewhere'
        : '';
    final confirmed = await confirmDelete(
      context,
      title: 'Delete this balance?',
      message:
          '${formats.longMonth(balance.month)} · '
          '${formats.wholeMoney(converted?.amount ?? balance.amount, currency)}'
          '$elsewhere${balance.oneOff ? ' · one-off' : ''}',
    );
    if (confirmed) await actions.deleteBalance(balance);
  }
}

class _SalaryTab extends ConsumerWidget {
  const _SalaryTab({required this.figures});

  final FinancesFigures figures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (figures.salaries.isEmpty) {
      return EmptyState(
        icon: Icons.payments_outlined,
        title: 'Add your first salary',
        message:
            'Add each payslip, net and gross, to follow your salary and its '
            'tax.',
        action: FilledButton(
          onPressed: () => context.go('/finances/salaries/new'),
          child: const Text('Add salary'),
        ),
      );
    }
    final months = figures.pay;
    final summary = months == null ? null : SalarySummary.of(months);
    // Each salary in the totals' currency (none while a rate is missing).
    final converted = {
      for (final month in months ?? const <SalaryMonth>[])
        month.salary.id: month,
    };
    final newestFirst = figures.salaries.reversed.toList();
    return CenteredListView(
      bottomPadding: 96,
      children: [
        _RatesNote(figures: figures),
        if (summary != null)
          SalaryCard(summary: summary, currency: figures.currency.code),
        const SizedBox(height: 16),
        FinanceChartsSection(tab: FinancesTab.salary, figures: figures),
        const SizedBox(height: 16),
        _EntriesCard(
          title: 'Salaries · ${newestFirst.length}',
          children: [
            for (final salary in newestFirst)
              SalaryRow(
                salary: salary,
                converted: converted[salary.id],
                currency: figures.currency.code,
                onEdit: () => context.go('/finances/salaries/${salary.id}'),
                onDelete: () =>
                    _delete(context, ref, salary, converted[salary.id]),
              ),
          ],
        ),
      ],
    );
  }

  /// Asks, naming the salary as its row shows it ([converted]: in the
  /// totals' currency), then deletes it.
  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Salary salary,
    SalaryMonth? converted,
  ) async {
    final formats = ref.read(formatsProvider);
    final actions = ref.read(financeActionsProvider);
    final currency = converted == null
        ? salary.currency.code
        : figures.currency.code;
    final confirmed = await confirmDelete(
      context,
      title: 'Delete this salary?',
      message:
          '${formats.longMonth(salary.month)} · '
          '${formats.wholeMoney(converted?.net ?? salary.net, currency)} net · '
          '${formats.wholeMoney(converted?.gross ?? salary.gross, currency)} '
          'gross',
    );
    if (confirmed) await actions.deleteSalary(salary);
  }
}

/// A list of balances or salaries in a card under its heading.
class _EntriesCard extends StatelessWidget {
  const _EntriesCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final (index, child) in children.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            child,
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// When some amount isn't in the totals' currency: the ECB rate it's
/// converted at, or why there's none yet.
class _RatesNote extends ConsumerWidget {
  const _RatesNote({required this.figures});

  final FinancesFigures figures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(financesNeedRatesProvider)) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final fetch = ref.watch(financesRatesProvider);
    final rates = ref.watch(fxRatesProvider).value;
    final missing = figures.savings == null || figures.pay == null;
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
                        : ref.read(financesRatesProvider.notifier).retry,
                    child: const Text('Try again'),
                  ),
                ),
              ],
            ),
    );
  }
}
