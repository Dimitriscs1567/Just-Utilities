import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/stocks/chart_spec.dart';
import '../../providers/stocks/price_refresh.dart';
import '../../providers/stocks/stocks_providers.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/charts_and_projections.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/refresh_status.dart';
import '../widgets/stocks_screen/overall_card.dart';
import '../widgets/stocks_screen/stock_card.dart';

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
                    const ChartsAndProjections(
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
