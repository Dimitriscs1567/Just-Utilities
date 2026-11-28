import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatting.dart';
import '../../../theme/app_theme.dart';
import '../../../ui/components/centered_list_view.dart';
import '../../../ui/components/confirm_dialog.dart';
import '../../../ui/components/empty_state.dart';
import '../domain/chart_spec.dart';
import '../domain/holdings.dart';
import '../domain/purchase.dart';
import '../domain/stock.dart';
import '../state/price_refresh.dart';
import '../state/providers.dart';
import '../state/stock_actions.dart';
import 'widgets/charts_section.dart';
import 'widgets/projections_card.dart';
import 'widgets/purchase_row.dart';
import 'widgets/refresh_status.dart';

enum _StockAction { delete }

/// One stock: its price, how it's doing, and its purchases.
class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({required this.stockId, super.key});

  final int stockId;

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  /// The holding last shown, kept on screen while the page slides away
  /// after its stock was deleted.
  StockHolding? _shown;

  int get stockId => widget.stockId;

  @override
  Widget build(BuildContext context) {
    final holdings = ref.watch(holdingsProvider).value;
    var holding = holdings
        ?.where((holding) => holding.stock.id == stockId)
        .firstOrNull;
    if (holding != null) {
      _shown = holding;
    } else if (!(ModalRoute.isCurrentOf(context) ?? true)) {
      holding = _shown;
    }
    if (holding == null) {
      // A stock that was just added is in the database before the holdings
      // catch up with it; only a stock that isn't there at all says so.
      final exists = holdings == null
          ? null
          : ref.watch(stockExistsProvider(stockId)).value;
      if (exists != false) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      return Scaffold(
        appBar: AppBar(title: const Text('Stocks')),
        body: EmptyState(
          icon: Icons.search_off,
          title: "This stock isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/stocks'),
            child: const Text('Back to Stocks'),
          ),
        ),
      );
    }

    final stock = holding.stock;
    final failure = ref.watch(
      priceRefreshProvider.select((state) => state.failures[stock.symbol]),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(stock.ticker),
        actions: [
          PopupMenuButton<_StockAction>(
            tooltip: 'Stock options',
            onSelected: (_) => _deleteStock(stock, holding!.purchases.length),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _StockAction.delete,
                child: Text('Delete stock'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/stocks/$stockId/purchases/new'),
        icon: const Icon(Icons.add),
        label: const Text('Add purchase'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.read(priceRefreshProvider.notifier).refresh(),
          child: CenteredListView(
            physics: const AlwaysScrollableScrollPhysics(),
            bottomPadding: 96,
            children: [
              _Header(holding: holding),
              if (failure != null) ...[
                const SizedBox(height: 12),
                ProblemBanner(
                  lines: ["Couldn't update ${stock.symbol}: $failure."],
                ),
              ],
              const SizedBox(height: 16),
              _Stats(holding: holding),
              const SizedBox(height: 16),
              ChartsSection(
                scope: ChartScope.stock(stockId),
                currency: stock.currency,
                holding: holding,
              ),
              const SizedBox(height: 16),
              ProjectionsCard(
                scope: ChartScope.stock(stockId),
                currency: stock.currency,
                ticker: stock.ticker,
              ),
              const SizedBox(height: 16),
              _Purchases(holding: holding),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteStock(Stock stock, int purchases) async {
    final actions = ref.read(stockActionsProvider);
    final confirmed = await confirmDelete(
      context,
      title: 'Delete ${stock.ticker}?',
      message: switch (purchases) {
        0 => 'It has no purchases.',
        1 => 'Its purchase is deleted too.',
        _ => 'Its $purchases purchases are deleted too.',
      },
    );
    if (!confirmed || !mounted) return;
    context.go('/stocks');
    await actions.deleteStock(stock);
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.holding});

  final StockHolding holding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final stock = holding.stock;
    final quote = holding.quote;
    final change = quote?.changeFraction;
    final now = DateTime.now();
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${stock.name} · ${stock.symbol}', style: secondary),
        const SizedBox(height: 8),
        if (quote == null)
          Text('No price yet', style: theme.textTheme.titleLarge)
        else ...[
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: formats.money(quote.price, stock.currency),
                  style: theme.textTheme.headlineSmall,
                ),
                if (change != null)
                  TextSpan(
                    text:
                        '  ${formats.signedPercent(change)} '
                        '${formats.session(quote.marketTime, now: now)}',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: FinanceColors.of(context).forValue(change),
                    ),
                  ),
              ],
            ),
          ),
          Text(
            '${stock.exchange} · ${formats.when(quote.marketTime, now: now, use24h: MediaQuery.alwaysUse24HourFormatOf(context))}',
            style: secondary,
          ),
        ],
      ],
    );
  }
}

class _Stats extends ConsumerWidget {
  const _Stats({required this.holding});

  final StockHolding holding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = ref.watch(formatsProvider);
    final currency = holding.stock.currency;
    final value = holding.value;
    final profit = holding.profit;
    final fraction = holding.profitFraction;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatTile(
                label: 'Value',
                value: value == null ? '—' : formats.money(value, currency),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatTile(
                label: 'Profit',
                value: profit == null
                    ? '—'
                    : [
                        formats.signedMoney(profit, currency),
                        if (fraction != null) formats.signedPercent(fraction),
                      ].join(' · '),
                color: profit == null
                    ? null
                    : FinanceColors.of(context).forValue(profit),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                label: 'Invested',
                value: formats.money(holding.invested, currency),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatTile(
                label: 'Shares',
                value: formats.shares(holding.shares),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _Purchases extends ConsumerWidget {
  const _Purchases({required this.holding});

  final StockHolding holding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stock = holding.stock;
    final newestFirst = holding.purchases.reversed.toList();

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              newestFirst.isEmpty
                  ? 'Purchases'
                  : 'Purchases · ${newestFirst.length}',
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (newestFirst.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text(
                'No purchases yet. Add each purchase as your broker shows it.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final (index, result) in newestFirst.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            PurchaseRow(
              result: result,
              currency: stock.currency,
              onEdit: () => context.go(
                '/stocks/${stock.id}/purchases/${result.purchase.id}',
              ),
              onDelete: () => _delete(context, ref, result.purchase),
            ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Purchase purchase,
  ) async {
    final formats = ref.read(formatsProvider);
    final actions = ref.read(stockActionsProvider);
    final currency = holding.stock.currency;
    final confirmed = await confirmDelete(
      context,
      title: 'Delete this purchase?',
      message:
          '${formats.date(purchase.date)} · '
          '${formats.money(purchase.amount, currency)} · '
          '${formats.shares(purchase.shares)} shares',
    );
    if (confirmed) await actions.deletePurchase(purchase);
  }
}
