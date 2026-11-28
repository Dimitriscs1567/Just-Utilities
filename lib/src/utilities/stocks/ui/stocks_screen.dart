import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../ui/components/centered_list_view.dart';
import '../../../ui/components/empty_state.dart';
import '../domain/chart_spec.dart';
import '../state/price_refresh.dart';
import '../state/providers.dart';
import 'widgets/charts_section.dart';
import 'widgets/overall_card.dart';
import 'widgets/projections_card.dart';
import 'widgets/refresh_status.dart';
import 'widgets/stock_card.dart';

/// The Stocks overview: the refresh status, every stock together, and each
/// stock.
class StocksScreen extends ConsumerWidget {
  const StocksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final holdings = ref.watch(holdingsProvider);
    final portfolio = ref.watch(portfolioProvider).value;
    final running = ref.watch(
      priceRefreshProvider.select((state) => state.running),
    );
    Future<void> refresh() => ref.read(priceRefreshProvider.notifier).refresh();

    final list = holdings.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stocks'),
        actions: [
          if (running)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: 'Refresh prices',
              icon: const Icon(Icons.refresh),
              onPressed: refresh,
            ),
          IconButton(
            tooltip: 'Add stock',
            icon: const Icon(Icons.add),
            onPressed: () => context.go('/stocks/add'),
          ),
        ],
      ),
      body: SafeArea(
        child: list == null
            ? Center(
                child: holdings.hasError
                    ? Text("Couldn't load your stocks: ${holdings.error}")
                    : const CircularProgressIndicator(),
              )
            : list.isEmpty
            ? EmptyState(
                icon: Icons.show_chart,
                title: 'Add your first stock',
                message: 'Search by name or ticker, then add your purchases.',
                action: FilledButton(
                  onPressed: () => context.go('/stocks/add'),
                  child: const Text('Add stock'),
                ),
              )
            : RefreshIndicator(
                onRefresh: refresh,
                child: CenteredListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    RefreshStatus(holdings: list),
                    const SizedBox(height: 12),
                    if (portfolio != null && list.any((h) => h.shares > 0)) ...[
                      OverallCard(portfolio: portfolio),
                      const SizedBox(height: 12),
                    ],
                    for (final holding in list) ...[
                      StockCard(
                        holding: holding,
                        onTap: () => context.go('/stocks/${holding.stock.id}'),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 16),
                    const ChartsSection(
                      scope: ChartScope.overview(),
                      currency: 'EUR',
                    ),
                    const SizedBox(height: 16),
                    const ProjectionsCard(
                      scope: ChartScope.overview(),
                      currency: 'EUR',
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
