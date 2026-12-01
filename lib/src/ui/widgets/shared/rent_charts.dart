import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/rent/rent_math.dart';
import '../../../models/shared/chart_period.dart';
import '../../../models/shared/dated_amounts.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import 'date_line_chart.dart';
import 'period_line.dart';
import 'year_row.dart';

/// What a Rent chart says with nothing to draw.
const rentChartEmpty = 'Its first month and payments will show here.';

/// The rent due and what's been paid, each a running total over the
/// period; the gap between them is what's unpaid.
class RentAndPaidChart extends ConsumerWidget {
  const RentAndPaidChart({
    required this.series,
    required this.currency,
    required this.period,
    super.key,
  });

  final RentSeries series;
  final String currency;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = series.first;
    if (first == null) return const ChartMessage(rentChartEmpty);
    final today = ref.watch(todayProvider);
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final start = period.start(today);
    final from = start ?? first.addDays(-1);
    final rent = runningTotal(series.rent, from: from, today: today);
    final paid = runningTotal(series.paid, from: from, today: today);
    String money(double value) => formats.wholeMoney(value, currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PeriodLine(
          period: period,
          first: YearMonth.of(first),
          figures: [
            ('${money(totalFrom(series.rent, start))} rent', null),
            ('${money(totalFrom(series.paid, start))} paid', null),
          ],
        ),
        DateLineChart(
          lines: [
            if (rent.isNotEmpty)
              DateLine(label: 'Rent', points: rent, color: scheme.tertiary),
            if (paid.isNotEmpty)
              DateLine(label: 'Paid', points: paid, color: scheme.primary),
          ],
          value: (value, {required axis}) =>
              axis ? formats.axisNumber(value) : money(value),
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [
            (scheme.tertiary, 'Rent', false),
            (scheme.primary, 'Paid', false),
          ],
        ),
      ],
    );
  }
}

/// Each year's rent as a bar, with what was paid in it; this year's bar is
/// outlined, as it's "so far".
class RentPerYearChart extends ConsumerWidget {
  const RentPerYearChart({
    required this.series,
    required this.currency,
    super.key,
  });

  final RentSeries series;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final years = rentYears(series);
    if (years.isEmpty) return const ChartMessage(rentChartEmpty);
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final thisYear = ref.watch(todayProvider).year;
    final largest = years.fold(
      0.0,
      (most, year) => math.max(most, year.rent.abs()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final year in years)
          YearRow(
            label: year.year == thisYear
                ? '${year.year} so far'
                : '${year.year}',
            fraction: largest == 0 ? 0 : year.rent.abs() / largest,
            color: theme.colorScheme.tertiary,
            outlined: year.year == thisYear,
            amount: formats.wholeMoney(year.rent, currency),
            detail: 'paid ${formats.wholeMoney(year.paid, currency)}',
          ),
      ],
    );
  }
}
