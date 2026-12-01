import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/rent/rent_chart.dart';
import '../../providers/rent/rent_actions.dart';
import '../../providers/rent/rent_providers.dart';
import '../widgets/rents_screen/rent_card.dart';
import '../widgets/rents_screen/rent_totals_card.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/currency_chip.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/rates_note.dart';
import '../widgets/shared/rent_charts_section.dart';

/// Rent's overview: the totals in the chip's currency, a card per rent,
/// "Add rent", the charts, and "Add payment".
class RentsScreen extends ConsumerWidget {
  const RentsScreen({super.key});

  static const _scope = RentScope.overview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figures = ref.watch(rentFiguresProvider);
    final currency = ref.watch(rentCurrencyProvider);
    final charts = ref.watch(rentChartsProvider(_scope)).value;
    final hasRents = figures?.work.isNotEmpty ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rent'),
        actions: [
          CurrencyChip(
            current: currency,
            onSelected: ref.read(rentActionsProvider).setCurrency,
          ),
        ],
      ),
      floatingActionButton: hasRents
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/rent/payments/new'),
              icon: const Icon(Icons.add),
              label: const Text('Add payment'),
            )
          : null,
      body: SafeArea(
        child: switch (figures) {
          null => const Center(child: CircularProgressIndicator()),
          final figures when figures.work.isEmpty => EmptyState(
            icon: Icons.key_outlined,
            title: 'Add your first rent',
            message:
                'Add a rent with what it costs a month, then the payments '
                'made for it; they pay its months oldest first.',
            action: FilledButton(
              onPressed: () => context.go('/rent/new'),
              child: const Text('Add rent'),
            ),
          ),
          final figures => CenteredListView(
            bottomPadding: 96,
            children: [
              RatesNote(
                needed: ref.watch(rentNeedRatesProvider),
                missing: figures.missingRates,
              ),
              if (figures.totals case final totals?) ...[
                RentTotalsCard(totals: totals, currency: currency.code),
                const SizedBox(height: 12),
              ],
              for (final status in figures.statuses) ...[
                RentCard(status: status),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/rent/new'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add rent'),
                  ),
                  if (charts != null && charts.isEmpty)
                    const AddRentChartButton(scope: _scope),
                ],
              ),
              const SizedBox(height: 16),
              RentChartsSection(scope: _scope, currency: currency.code),
            ],
          ),
        },
      ),
    );
  }
}
