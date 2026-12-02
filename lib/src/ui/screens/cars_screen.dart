import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/cars/cars_chart.dart';
import '../../providers/cars/car_actions.dart';
import '../../providers/cars/cars_providers.dart';
import '../widgets/cars_screen/car_card.dart';
import '../widgets/cars_screen/cars_totals_card.dart';
import '../widgets/shared/cars_charts_section.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/currency_chip.dart';
import '../widgets/shared/empty_state.dart';

/// Cars' overview: the totals (the cost in the chip's currency), a card per
/// car, "Add car", the charts, and "Add km".
class CarsScreen extends ConsumerWidget {
  const CarsScreen({super.key});

  static const _scope = CarsScope.overview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figures = ref.watch(carsFiguresProvider);
    final currency = ref.watch(carsCurrencyProvider);
    final charts = ref.watch(carsChartsProvider(_scope)).value;
    final hasCars = figures?.work.isNotEmpty ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cars'),
        actions: [
          CurrencyChip(
            current: currency,
            onSelected: ref.read(carActionsProvider).setCurrency,
          ),
        ],
      ),
      floatingActionButton: hasCars
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/cars/km/new'),
              icon: const Icon(Icons.add),
              label: const Text('Add km'),
            )
          : null,
      body: SafeArea(
        child: switch (figures) {
          null => const Center(child: CircularProgressIndicator()),
          final figures when figures.work.isEmpty => EmptyState(
            icon: Icons.directions_car_outlined,
            title: 'Add your first car',
            message:
                'Add a car with what it cost, then the kilometers it does '
                'each month and its tyres.',
            action: FilledButton(
              onPressed: () => context.go('/cars/new'),
              child: const Text('Add car'),
            ),
          ),
          final figures => CenteredListView(
            bottomPadding: 96,
            children: [
              CarsTotalsCard(figures: figures),
              const SizedBox(height: 12),
              for (final work in figures.work) ...[
                CarCard(work: work),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/cars/new'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add car'),
                  ),
                  if (charts != null && charts.isEmpty)
                    const AddCarsChartButton(scope: _scope),
                ],
              ),
              const SizedBox(height: 16),
              const CarsChartsSection(scope: _scope),
            ],
          ),
        },
      ),
    );
  }
}
