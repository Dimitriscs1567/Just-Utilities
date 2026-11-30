import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/finances/finances_math.dart';
import '../../../models/shared/chart_period.dart';
import '../../../models/shared/local_date.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import '../shared/date_line_chart.dart';
import '../shared/period_line.dart';
import '../shared/year_row.dart';

/// The salaries of [months] in [period]; a message instead when there are
/// none.
(List<SalaryMonth>?, String?) _inPeriod(
  List<SalaryMonth> months,
  LocalDate? start,
) {
  final shown = [
    for (final month in months)
      if (monthInPeriod(month.month, start)) month,
  ];
  if (shown.isNotEmpty) return (shown, null);
  return (
    null,
    months.isEmpty
        ? 'Add salaries to see this chart.'
        : 'No salaries in this period.',
  );
}

/// Net and gross, month by month.
class SalaryOverTimeChart extends ConsumerWidget {
  const SalaryOverTimeChart({
    required this.months,
    required this.currency,
    required this.period,
    super.key,
  });

  /// Every salary, in the totals' currency.
  final List<SalaryMonth> months;
  final String currency;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = period.start(ref.watch(todayProvider));
    final (shown, message) = _inPeriod(months, start);
    if (shown == null) return ChartMessage(message!);
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final last = shown.last;
    final dots = shown.length <= 24;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateLineChart(
          monthly: true,
          lines: [
            DateLine(
              label: 'Gross',
              points: [for (final m in shown) (m.month.firstDay, m.gross)],
              color: scheme.tertiary,
              dots: dots,
            ),
            DateLine(
              label: 'Net',
              points: [for (final m in shown) (m.month.firstDay, m.net)],
              color: scheme.primary,
              dots: dots,
            ),
          ],
          value: (value, {required axis}) => axis
              ? formats.axisNumber(value)
              : formats.wholeMoney(value, currency),
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [
            (
              scheme.primary,
              'Net ${formats.wholeMoney(last.net, currency)}',
              false,
            ),
            (
              scheme.tertiary,
              'Gross ${formats.wholeMoney(last.gross, currency)}',
              false,
            ),
          ],
        ),
      ],
    );
  }
}

/// Each month's tax as a % of gross; above it, the period's (each month
/// weighing by its gross).
class TaxOverTimeChart extends ConsumerWidget {
  const TaxOverTimeChart({
    required this.months,
    required this.period,
    super.key,
  });

  final List<SalaryMonth> months;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = period.start(ref.watch(todayProvider));
    final (shown, message) = _inPeriod(months, start);
    if (shown == null) return ChartMessage(message!);
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final tax = SalaryTotal.of(shown).taxFraction;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tax != null)
          PeriodLine(
            period: period,
            first: months.first.month,
            figures: [('tax ${formats.shortPercent(tax)} of gross', null)],
          ),
        DateLineChart(
          monthly: true,
          lines: [
            DateLine(
              label: 'Tax',
              points: [
                for (final m in shown) (m.month.firstDay, m.taxFraction),
              ],
              color: scheme.primary,
              dots: shown.length <= 24,
            ),
          ],
          value: (value, {required axis}) =>
              axis ? formats.axisPercent(value) : formats.shortPercent(value),
        ),
      ],
    );
  }
}

/// Each year's net pay as a bar, with its gross and tax % (each month
/// weighing by its gross), and how many months it has when not 12; this
/// year's bar is outlined, as it's "so far".
class SalaryPerYearChart extends ConsumerWidget {
  const SalaryPerYearChart({
    required this.months,
    required this.currency,
    super.key,
  });

  final List<SalaryMonth> months;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final years = salaryYears(months);
    if (years.isEmpty) {
      return const ChartMessage('Add salaries to see this chart.');
    }
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final thisYear = ref.watch(todayProvider).year;
    final largest = years.fold(
      0.0,
      (most, year) => math.max(most, year.total.net),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final year in years)
          YearRow(
            label: year.year == thisYear
                ? '${year.year} so far'
                : '${year.year}',
            fraction: largest == 0 ? 0 : year.total.net / largest,
            color: theme.colorScheme.primary,
            outlined: year.year == thisYear,
            amount: '${formats.wholeMoney(year.total.net, currency)} net',
            detail: [
              '${formats.wholeMoney(year.total.gross, currency)} gross',
              if (year.total.taxFraction case final tax?)
                'tax ${formats.shortPercent(tax)}',
              if (year.total.months < 12)
                formats.count(year.total.months, 'month', 'months'),
            ].join(' · '),
          ),
      ],
    );
  }
}
