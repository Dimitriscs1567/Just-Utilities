import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/stocks/chart_spec.dart';
import '../../../models/stocks/holdings.dart';
import '../../../models/stocks/yearly_earnings.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/stocks/stocks_providers.dart';
import '../../theme/app_theme.dart';
import 'date_line_chart.dart';
import 'empty_chart_message.dart';
import 'value_charts.dart';
import 'year_bar.dart';

/// One bar per calendar year with what was earned in it, and under the
/// amount its % of the money invested on average; the current year is
/// outlined, as it's "so far". Tapping a year opens how its figures come
/// about.
class YearlyEarningsChart extends ConsumerWidget {
  const YearlyEarningsChart({
    required this.scope,
    required this.currency,
    super.key,
  });

  final ChartScope scope;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final years = ref.watch(yearlyEarningsProvider(scope));
    if (!years.hasValue) return const ChartLoading();
    final list = years.value;
    if (list == null) {
      return const ChartMessage(
        "A year's earnings need its last price; refresh the prices.",
      );
    }
    if (list.isEmpty) return EmptyChartMessage(scope: scope);
    final largest = list.fold(
      0.0,
      (most, year) => math.max(most, year.earnings.earned.abs()),
    );
    final holdings =
        ref.watch(holdingsProvider).value ?? const <StockHolding>[];
    final stocks = [
      for (final holding in holdings)
        if (holding.purchases.isNotEmpty &&
            (scope.isOverview || holding.stock.id == scope.stockId))
          holding.stock,
    ];
    return Column(
      children: [
        for (final year in list.reversed)
          _YearRow(
            key: ValueKey(year.year),
            year: year,
            largest: largest,
            currency: currency,
            itself: stocks.length == 1
                ? '${stocks.single.ticker} itself'
                : 'Your stocks themselves',
          ),
      ],
    );
  }
}

/// A year: its bar and figures, and once tapped its details under them.
class _YearRow extends ConsumerStatefulWidget {
  const _YearRow({
    required this.year,
    required this.largest,
    required this.currency,
    required this.itself,
    super.key,
  });

  final YearEarnings year;

  /// The most any year earned or lost: a full bar.
  final double largest;
  final String currency;

  /// What the investment's own return is called: "VUAA itself".
  final String itself;

  @override
  ConsumerState<_YearRow> createState() => _YearRowState();
}

class _YearRowState extends ConsumerState<_YearRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final formats = ref.watch(formatsProvider);
    final year = widget.year;
    final earned = year.earnings.earned;
    final color = earned < 0 ? FinanceColors.of(context).loss : scheme.tertiary;
    final fraction = widget.largest == 0 ? 0.0 : earned.abs() / widget.largest;
    return Column(
      children: [
        MergeSemantics(
          child: Semantics(
            button: true,
            expanded: _open,
            child: _RowInkWell(
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        year.complete ? '${year.year}' : '${year.year} so far',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) => Align(
                          alignment: Alignment.centerLeft,
                          child: YearBar(
                            width: math.max(4, constraints.maxWidth * fraction),
                            color: color,
                            outlined: !year.complete,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 104,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formats.signedMoney(earned, widget.currency),
                            textAlign: TextAlign.end,
                            style: theme.textTheme.bodyMedium,
                          ),
                          if (year.earnings.earnedFraction case final fraction?)
                            Text(
                              formats.signedPercent(fraction),
                              textAlign: TextAlign.end,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _open ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_open)
          _YearDetails(
            year: year,
            currency: widget.currency,
            itself: widget.itself,
          ),
      ],
    );
  }
}

/// An [InkWell] whose highlight reaches a little into the card's padding on
/// both sides, so it doesn't end at the row's text.
class _RowInkWell extends InkResponse {
  const _RowInkWell({super.onTap, super.child})
    : super(
        containedInkWell: true,
        highlightShape: BoxShape.rectangle,
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      );

  @override
  RectCallback? getRectCallback(RenderBox referenceBox) =>
      () => const EdgeInsets.fromLTRB(
        8,
        0,
        4,
        0,
      ).inflateRect(Offset.zero & referenceBox.size);
}

/// How a year's figures come about: its value at the start, the money
/// added, its value at the end, and the money invested on average, which
/// its % is of; then how the investment itself did.
class _YearDetails extends ConsumerWidget {
  const _YearDetails({
    required this.year,
    required this.currency,
    required this.itself,
  });

  final YearEarnings year;
  final String currency;
  final String itself;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final formats = ref.watch(formatsProvider);
    final earnings = year.earnings;
    final lines = [
      if (year.firstBuy case final firstBuy?)
        ('First buy', formats.dayMonth(firstBuy))
      else
        ('Worth on 1 Jan', formats.money(earnings.startValue, currency)),
      ('Money added', formats.money(earnings.added, currency)),
      (
        year.complete ? 'Worth on 31 Dec' : 'Worth now',
        formats.money(earnings.endValue, currency),
      ),
      (
        'Invested on average',
        formats.money(earnings.averageInvested, currency),
      ),
      if (earnings.growth case final growth?)
        (itself, formats.signedPercent(growth)),
    ];
    final style = theme.textTheme.bodyMedium?.copyWith(fontSize: 13);
    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          for (final (label, value) in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: style?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(value, style: style),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
