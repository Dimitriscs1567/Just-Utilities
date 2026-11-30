import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/shared/local_date.dart';
import '../../models/stocks/symbol_match.dart';
import '../../models/stocks/yahoo_chart.dart';
import '../../models/stocks/yahoo_exception.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/stocks/price_refresh.dart';
import '../../providers/stocks/stock_actions.dart';
import '../../providers/stocks/stocks_providers.dart';

/// Searches Yahoo Finance as you type; every result loads its price, and one
/// tap adds it and opens it.
class AddStockScreen extends ConsumerStatefulWidget {
  const AddStockScreen({super.key});

  @override
  ConsumerState<AddStockScreen> createState() => _AddStockScreenState();
}

class _AddStockScreenState extends ConsumerState<AddStockScreen> {
  static const _debounce = Duration(milliseconds: 400);

  final _controller = TextEditingController();
  final _chartFrom = LocalDate.today().addDays(-historyMarginDays);
  Timer? _timer;

  /// Bumped by every search, so answers to older ones are dropped.
  int _search = 0;
  String _query = '';
  bool _searching = false;
  String? _error;
  List<SymbolMatch> _matches = const [];
  final _charts = <String, AsyncValue<YahooChart>>{};
  bool _adding = false;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _timer?.cancel();
    _timer = Timer(_debounce, () => _run(text.trim()));
    setState(() {});
  }

  Future<void> _run(String query) async {
    _timer?.cancel();
    final search = ++_search;
    setState(() {
      _query = query;
      _error = null;
      _matches = const [];
      _charts.clear();
      _searching = query.isNotEmpty;
    });
    if (query.isEmpty) return;
    final yahoo = ref.read(yahooFinanceProvider);
    try {
      final matches = (await yahoo.search(query))
          .where((match) => holdableKinds.contains(match.kind))
          .toList();
      if (!mounted || search != _search) return;
      setState(() {
        _searching = false;
        _matches = matches;
        for (final match in matches) {
          _charts[match.symbol] = const AsyncLoading();
        }
      });
      for (final match in matches) {
        unawaited(
          _loadPrice(
            match.symbol,
            search,
            () => yahoo.chart(match.symbol, from: _chartFrom),
          ),
        );
      }
    } on YahooException catch (e) {
      if (!mounted || search != _search) return;
      setState(() {
        _searching = false;
        _error = e.message;
      });
    }
  }

  /// Shows [symbol]'s chart from [load] in its row, unless a newer search
  /// than [search] replaced the rows.
  Future<void> _loadPrice(
    String symbol,
    int search,
    Future<YahooChart> Function() load,
  ) async {
    AsyncValue<YahooChart> result;
    try {
      result = AsyncData(await load());
    } on YahooException catch (e, stack) {
      result = AsyncError(e, stack);
    }
    if (!mounted || search != _search) return;
    setState(() => _charts[symbol] = result);
  }

  Future<void> _add(SymbolMatch match, YahooChart chart) async {
    if (_adding) return;
    setState(() => _adding = true);
    final actions = ref.read(stockActionsProvider);
    final stock = await actions.addStock(match, chart, chartFrom: _chartFrom);
    if (mounted) context.go('/stocks/${stock.id}');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stocks = ref.watch(stocksProvider).value ?? const [];
    final added = {for (final stock in stocks) stock.symbol: stock.id};

    return Scaffold(
      appBar: AppBar(title: const Text('Add stock')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Name or ticker, e.g. VUAA or Apple',
                      suffixIcon: _controller.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _controller.clear();
                                unawaited(_run(''));
                              },
                            ),
                    ),
                    onChanged: _onChanged,
                    onSubmitted: (text) => _run(text.trim()),
                  ),
                ),
                if (_searching || _adding) const LinearProgressIndicator(),
                Expanded(child: _results(theme, added)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _results(ThemeData theme, Map<String, int?> added) {
    Widget message(String text, {Widget? action}) => Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          ?action,
        ],
      ),
    );

    if (_error case final error?) {
      return message(
        "Couldn't search: $error.",
        action: TextButton(
          onPressed: () => _run(_query),
          child: const Text('Try again'),
        ),
      );
    }
    if (_query.isEmpty) {
      return message(
        'Search Yahoo Finance for stocks, ETFs and funds by name or ticker.',
      );
    }
    if (_searching) return const SizedBox.shrink();
    if (_matches.isEmpty) {
      return message('No stocks, ETFs or funds match "$_query".');
    }
    return ListView.separated(
      itemCount: _matches.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final match = _matches[index];
        final chart = _charts[match.symbol] ?? const AsyncLoading();
        final existing = added[match.symbol];
        return _ResultTile(
          match: match,
          chart: chart,
          added: added.containsKey(match.symbol),
          onTap: existing != null
              ? () => context.go('/stocks/$existing')
              : switch (chart) {
                  AsyncData(:final value) when !_adding => () => _add(
                    match,
                    value,
                  ),
                  _ => null,
                },
        );
      },
    );
  }
}

class _ResultTile extends ConsumerWidget {
  const _ResultTile({
    required this.match,
    required this.chart,
    required this.added,
    required this.onTap,
  });

  final SymbolMatch match;
  final AsyncValue<YahooChart> chart;
  final bool added;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final Widget trailing;
    if (added) {
      trailing = Text(
        'Added',
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
        ),
      );
    } else {
      trailing = switch (chart) {
        AsyncData(value: final chart) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formats.money(chart.price, chart.currency),
              style: theme.textTheme.titleSmall,
            ),
            Text(chart.currency, style: secondary),
          ],
        ),
        AsyncError() => Text('No price', style: secondary),
        _ => const SizedBox.square(
          dimension: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      };
    }

    return ListTile(
      enabled: onTap != null,
      onTap: onTap,
      title: Text(match.symbol),
      subtitle: Text(
        [
          match.name,
          if (match.exchange.isNotEmpty) match.exchange,
          if (match.type.isNotEmpty) match.type,
        ].join(' · '),
        style: secondary,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: trailing,
    );
  }
}
