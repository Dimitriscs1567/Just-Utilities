import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/cars/cars_math.dart';
import '../../../models/cars/km.dart';
import '../../../models/shared/chart_period.dart';
import '../../../models/shared/dated_amounts.dart';
import '../../../models/shared/local_date.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import 'allocation_chart.dart' show seriesColor;
import 'date_line_chart.dart';
import 'money_per_month_chart.dart' show chartMonths;
import 'month_bar_chart.dart';
import 'period_line.dart';
import 'year_row.dart';

/// What a kilometer chart says with nothing to draw.
const kmChartEmpty = 'Add kilometers to see this chart.';

/// How many months of [events] (each month on its 1st) have an entry from
/// [first] on.
int _monthsWithKm(List<DatedAmount> events, YearMonth first) => {
  for (final (date, _) in events)
    if (!YearMonth.of(date).isBefore(first)) YearMonth.of(date),
}.length;

/// The km of each month of the period ([events]: each month's km on its
/// 1st); above it, the period's km and a month on average over its months
/// with km.
class KmPerMonthChart extends ConsumerWidget {
  const KmPerMonthChart({
    required this.events,
    required this.period,
    super.key,
  });

  final List<DatedAmount> events;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final months = chartMonths(events, period, ref);
    if (months == null) {
      return ChartMessage(
        events.isEmpty ? kmChartEmpty : 'No km in this period.',
      );
    }
    final formats = ref.watch(formatsProvider);
    final bars = monthlyTotals(events, months.$1, months.$2);
    final total = bars.fold(0.0, (sum, bar) => sum + bar.$2);
    final counted = _monthsWithKm(events, months.$1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PeriodLine(
          period: period,
          first: months.$1,
          figures: [
            (formats.km(total), null),
            if (counted > 0) ('${formats.km(total / counted)} a month', null),
          ],
        ),
        MonthBarChart(
          bars: bars,
          value: (value, {required axis}) =>
              axis ? formats.axisNumber(value) : formats.km(value),
        ),
      ],
    );
  }
}

/// Each year's km as a bar, with a month on average over its months with
/// km; this year's bar is outlined, as it's "so far".
class KmPerYearChart extends ConsumerWidget {
  const KmPerYearChart({required this.events, super.key});

  final List<DatedAmount> events;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final years = kmYears(events);
    if (years.isEmpty) return const ChartMessage(kmChartEmpty);
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final thisYear = ref.watch(todayProvider).year;
    final largest = years.fold(0.0, (most, year) => math.max(most, year.km));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final year in years)
          YearRow(
            label: year.year == thisYear
                ? '${year.year} so far'
                : '${year.year}',
            fraction: largest == 0 ? 0 : year.km / largest,
            color: theme.colorScheme.tertiary,
            outlined: year.year == thisYear,
            amount: formats.km(year.km),
            detail: [
              '${formats.km(year.average)} a month',
              if (year.months != 12)
                formats.count(year.months, 'month', 'months'),
            ].join(' · '),
          ),
      ],
    );
  }
}

/// The km added up month by month (each month on its 1st, with its own
/// km); above it, the period's km and the total.
class TotalKmChart extends ConsumerWidget {
  const TotalKmChart({required this.events, required this.period, super.key});

  final List<DatedAmount> events;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final months = chartMonths(events, period, ref);
    if (months == null) {
      return ChartMessage(
        events.isEmpty ? kmChartEmpty : 'No km in this period.',
      );
    }
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final (first, last) = months;
    var total = 0.0;
    for (final (date, km) in events) {
      if (YearMonth.of(date).isBefore(first)) total += km;
    }
    final before = total;
    final points = <(LocalDate, double)>[];
    for (final (month, km) in monthlyTotals(events, first, last)) {
      total += km;
      points.add((month.firstDay, total));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PeriodLine(
          period: period,
          first: first,
          figures: [
            (formats.km(total - before), null),
            ('${formats.km(total)} in all', null),
          ],
        ),
        DateLineChart(
          monthly: true,
          lines: [
            DateLine(label: 'Total', points: points, color: scheme.primary),
          ],
          value: (value, {required axis}) =>
              axis ? formats.axisNumber(value) : formats.km(value),
        ),
      ],
    );
  }
}

/// Each car's share of the period's km: a ring and a list.
class KmByCarChart extends ConsumerWidget {
  const KmByCarChart({required this.work, required this.period, super.key});

  /// Every car, in the order they were added.
  final List<CarWork> work;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = period.start(ref.watch(todayProvider));
    final first = start == null ? null : YearMonth.of(start);
    final shares = [
      for (final car in work)
        (
          car.car.name,
          sumKm([
            for (final entry in car.km)
              if (first == null || !entry.month.isBefore(first)) entry.km,
          ]),
        ),
    ].where((share) => share.$2 > 0).toList();
    if (shares.isEmpty) {
      return ChartMessage(
        work.every((car) => car.km.isEmpty)
            ? kmChartEmpty
            : 'No km in this period.',
      );
    }
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final total = sumKm([for (final (_, km) in shares) km]);
    return Row(
      children: [
        SizedBox(
          width: 120,
          height: 120,
          child: PieChart(
            PieChartData(
              startDegreeOffset: -90,
              centerSpaceRadius: 34,
              sectionsSpace: shares.length > 1 ? 2 : 0,
              pieTouchData: PieTouchData(enabled: false),
              sections: [
                for (final (index, (_, km)) in shares.indexed)
                  PieChartSectionData(
                    value: km,
                    color: seriesColor(theme.colorScheme, index),
                    radius: 18,
                    showTitle: false,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, (name, km)) in shares.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 5,
                        backgroundColor: seriesColor(theme.colorScheme, index),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(name, overflow: TextOverflow.ellipsis),
                      ),
                      Text(
                        '${formats.km(km)} · '
                        '${formats.shortPercent(km / total)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
