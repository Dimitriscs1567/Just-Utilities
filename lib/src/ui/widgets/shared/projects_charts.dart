import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/projects_math.dart';
import '../../../models/shared/chart_period.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import 'allocation_chart.dart' show seriesColor;
import 'date_line_chart.dart';
import 'month_bar_chart.dart';
import 'period_line.dart';
import 'year_row.dart';

/// The months a monthly chart shows: from the period's start (or the first
/// month with something in [events]) to this month; null when there's
/// nothing to show.
(YearMonth, YearMonth)? _months(
  List<DatedAmount> events,
  ChartPeriod period,
  WidgetRef ref,
) {
  if (events.isEmpty) return null;
  final today = ref.watch(todayProvider);
  var first = YearMonth.of(events.first.$1);
  for (final (date, _) in events) {
    final month = YearMonth.of(date);
    if (month.isBefore(first)) first = month;
  }
  if (period.start(today) case final start?) {
    final from = YearMonth.of(start);
    if (from.isAfter(first)) first = from;
  }
  final last = YearMonth.of(today);
  return first.isAfter(last) ? null : (first, last);
}

/// What the work is worth and what's been paid, each a running total over
/// the period; the gap between them is what's owed.
class EarnedAndPaidChart extends ConsumerWidget {
  const EarnedAndPaidChart({
    required this.series,
    required this.currency,
    required this.period,
    super.key,
  });

  final ProjectsSeries series;
  final String currency;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = series.first;
    if (first == null) {
      return const ChartMessage('Log hours to see this chart.');
    }
    final today = ref.watch(todayProvider);
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final start = period.start(today);
    final from = start ?? first.addDays(-1);
    final earned = runningTotal(series.earned, from: from, today: today);
    final paid = runningTotal(series.paid, from: from, today: today);
    String money(double value) => formats.wholeMoney(value, currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PeriodLine(
          period: period,
          first: YearMonth.of(first),
          figures: [
            ('${money(totalFrom(series.earned, start))} earned', null),
            ('${money(totalFrom(series.paid, start))} paid', null),
          ],
        ),
        DateLineChart(
          lines: [
            if (earned.isNotEmpty)
              DateLine(label: 'Earned', points: earned, color: scheme.primary),
            if (paid.isNotEmpty)
              DateLine(label: 'Paid', points: paid, color: scheme.tertiary),
          ],
          value: (value, {required axis}) =>
              axis ? formats.axisNumber(value) : money(value),
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [
            (scheme.primary, 'Earned', false),
            (scheme.tertiary, 'Paid', false),
          ],
        ),
      ],
    );
  }
}

/// The hours of each month of the period; above it, the period's hours and
/// a month on average.
class HoursPerMonthChart extends ConsumerWidget {
  const HoursPerMonthChart({
    required this.series,
    required this.period,
    super.key,
  });

  final ProjectsSeries series;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final months = _months(series.hours, period, ref);
    if (months == null) {
      return ChartMessage(
        series.hours.isEmpty
            ? 'Log hours to see this chart.'
            : 'No hours in this period.',
      );
    }
    final formats = ref.watch(formatsProvider);
    final bars = monthlyTotals(series.hours, months.$1, months.$2);
    final total = bars.fold(0.0, (sum, bar) => sum + bar.$2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PeriodLine(
          period: period,
          first: months.$1,
          figures: [
            (formats.hours(total), null),
            ('${formats.hours(total / bars.length)} a month', null),
          ],
        ),
        MonthBarChart(
          bars: bars,
          value: (value, {required axis}) =>
              axis ? formats.axisNumber(value) : formats.hours(value),
        ),
      ],
    );
  }
}

/// Money of each month of the period ([events]: what was earned, or
/// paid); above it, the period's total and a month on average.
class MoneyPerMonthChart extends ConsumerWidget {
  const MoneyPerMonthChart({
    required this.events,
    required this.currency,
    required this.period,
    required this.empty,
    super.key,
  });

  final List<DatedAmount> events;
  final String currency;
  final ChartPeriod period;

  /// What it says without any [events]: "Add payments to see this chart."
  final String empty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final months = _months(events, period, ref);
    if (months == null) {
      return ChartMessage(events.isEmpty ? empty : 'Nothing in this period.');
    }
    final formats = ref.watch(formatsProvider);
    final bars = monthlyTotals(events, months.$1, months.$2);
    final total = bars.fold(0.0, (sum, bar) => sum + bar.$2);
    String money(double value) => formats.wholeMoney(value, currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PeriodLine(
          period: period,
          first: months.$1,
          figures: [
            (money(total), null),
            ('${money(total / bars.length)} a month', null),
          ],
        ),
        MonthBarChart(
          bars: bars,
          value: (value, {required axis}) =>
              axis ? formats.axisNumber(value) : money(value),
        ),
      ],
    );
  }
}

/// Each year's earnings as a bar, with its hours and what was paid in it;
/// this year's bar is outlined, as it's "so far".
class ProjectsPerYearChart extends ConsumerWidget {
  const ProjectsPerYearChart({
    required this.series,
    required this.currency,
    super.key,
  });

  final ProjectsSeries series;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final years = yearlyTotals(series);
    if (years.isEmpty) {
      return const ChartMessage('Log hours to see this chart.');
    }
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final thisYear = ref.watch(todayProvider).year;
    final largest = years.fold(
      0.0,
      (most, year) => math.max(most, year.earned.abs()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final year in years)
          YearRow(
            label: year.year == thisYear
                ? '${year.year} so far'
                : '${year.year}',
            fraction: largest == 0 ? 0 : year.earned.abs() / largest,
            color: theme.colorScheme.tertiary,
            outlined: year.year == thisYear,
            amount: formats.wholeMoney(year.earned, currency),
            detail: [
              formats.hours(year.hours),
              'paid ${formats.wholeMoney(year.paid, currency)}',
            ].join(' · '),
          ),
      ],
    );
  }
}

/// Each project's share of the period's hours: a ring and a list.
class HoursByProjectChart extends ConsumerWidget {
  const HoursByProjectChart({
    required this.series,
    required this.period,
    super.key,
  });

  final ProjectsSeries series;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = period.start(ref.watch(todayProvider));
    final shares = hoursByProject(series, start);
    if (shares.isEmpty) {
      return ChartMessage(
        series.hours.isEmpty
            ? 'Log hours to see this chart.'
            : 'No hours in this period.',
      );
    }
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final total = shares.fold(0.0, (sum, share) => sum + share.$2);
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
                for (final (index, (_, hours)) in shares.indexed)
                  PieChartSectionData(
                    value: hours,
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
              for (final (index, (project, hours)) in shares.indexed)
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
                        child: Text(
                          project.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${formats.hours(hours)} · '
                        '${formats.shortPercent(hours / total)}',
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
