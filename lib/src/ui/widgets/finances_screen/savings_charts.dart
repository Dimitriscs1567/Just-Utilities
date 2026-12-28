import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/finances/finances_math.dart';
import '../../../models/shared/chart_period.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import '../../theme/app_theme.dart';
import '../shared/date_line_chart.dart';
import '../shared/month_bar_chart.dart';
import '../shared/period_line.dart';
import '../shared/year_row.dart';

/// The balance at the end of each month of the period.
class BalanceOverTimeChart extends ConsumerWidget {
  const BalanceOverTimeChart({
    required this.months,
    required this.currency,
    required this.period,
    super.key,
  });

  /// Every balance, in the totals' currency.
  final List<SavingsMonth> months;
  final String currency;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = period.start(ref.watch(todayProvider));
    final shown = [
      for (final month in months)
        if (monthInPeriod(month.month, start)) month,
    ];
    if (shown.isEmpty) {
      return ChartMessage(
        months.isEmpty
            ? 'Add balances to see this chart.'
            : 'No balances in this period.',
      );
    }
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final last = shown.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateLineChart(
          monthly: true,
          lines: [
            DateLine(
              label: 'Balance',
              points: [
                for (final month in shown) (month.month.firstDay, month.amount),
              ],
              color: scheme.primary,
              dots: shown.length <= 24,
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
              'End of ${formats.month(last.month)} '
                  '${formats.wholeMoney(last.amount, currency)}',
              false,
            ),
          ],
        ),
      ],
    );
  }
}

/// What each month of the period saved (its balance's change plus its
/// other savings), one-offs left out; above it, what the period saved and
/// a month on average.
class SavingsPerMonthChart extends ConsumerWidget {
  const SavingsPerMonthChart({
    required this.months,
    required this.netPay,
    required this.currency,
    required this.period,
    super.key,
  });

  final List<SavingsMonth> months;
  final Map<YearMonth, double> netPay;
  final String currency;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = period.start(ref.watch(todayProvider));
    final shown = [
      for (final month in months)
        if (month.counts && monthInPeriod(month.month, start)) month,
    ];
    if (shown.isEmpty) {
      return ChartMessage(
        months.length < 2
            ? 'Add two balances to see what a month saved.'
            : 'No savings in this period.',
      );
    }
    final formats = ref.watch(formatsProvider);
    final finance = FinanceColors.of(context);
    final total = SavingsTotal.of(shown, netPay);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PeriodLine(
          period: period,
          first: months.first.month,
          figures: [
            (
              formats.signedWholeMoney(total.saved, currency),
              finance.forValue(total.saved),
            ),
            if (total.perMonth case final perMonth?)
              ('${formats.wholeMoney(perMonth, currency)} a month', null),
          ],
        ),
        MonthBarChart(
          bars: [for (final month in shown) (month.month, month.saved!)],
          value: (value, {required axis}) => axis
              ? formats.axisNumber(value)
              : formats.signedWholeMoney(value, currency),
        ),
      ],
    );
  }
}

/// Each year's savings, one-offs left out, with a month on average and the
/// share of the net pay they were made from; this year's bar is outlined, as
/// it's "so far".
class SavingsPerYearChart extends ConsumerWidget {
  const SavingsPerYearChart({
    required this.months,
    required this.netPay,
    required this.currency,
    super.key,
  });

  final List<SavingsMonth> months;
  final Map<YearMonth, double> netPay;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final years = savingsYears(months, netPay);
    if (years.isEmpty) {
      return const ChartMessage('Add two balances to see what a year saved.');
    }
    final theme = Theme.of(context);
    final finance = FinanceColors.of(context);
    final formats = ref.watch(formatsProvider);
    final thisYear = ref.watch(todayProvider).year;
    final largest = years.fold(
      0.0,
      (most, year) => math.max(most, year.total.saved.abs()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final year in years)
          YearRow(
            label: year.year == thisYear
                ? '${year.year} so far'
                : '${year.year}',
            fraction: largest == 0 ? 0 : year.total.saved.abs() / largest,
            color: year.total.saved < 0
                ? finance.loss
                : theme.colorScheme.tertiary,
            outlined: year.year == thisYear,
            amount: formats.signedWholeMoney(year.total.saved, currency),
            detail: [
              if (year.total.perMonth case final perMonth?)
                '${formats.wholeMoney(perMonth, currency)} a month',
              if (year.total.shareOfNetPay case final share?)
                '${formats.shortPercent(share)} of net pay',
            ].join(' · '),
          ),
      ],
    );
  }
}

/// Each month's savings as a share of the previous month's net pay (paid at
/// its end, so that's what they were made from); above it, the period's
/// share.
class ShareOfNetPayChart extends ConsumerWidget {
  const ShareOfNetPayChart({
    required this.months,
    required this.netPay,
    required this.period,
    super.key,
  });

  final List<SavingsMonth> months;
  final Map<YearMonth, double> netPay;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = period.start(ref.watch(todayProvider));
    final shown = [
      for (final month in months)
        if (monthInPeriod(month.month, start)) month,
    ];
    final bars = shareOfNetPayByMonth(shown, netPay);
    final share = SavingsTotal.of(shown, netPay).shareOfNetPay;
    if (bars.isEmpty || share == null) {
      return ChartMessage(
        months.length < 2 || netPay.isEmpty
            ? 'Add balances and salaries to see this chart.'
            : "No month in this period has savings and the previous month's "
                  'salary.',
      );
    }
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PeriodLine(
          period: period,
          first: months.first.month,
          figures: [('${formats.shortPercent(share)} of net pay saved', null)],
        ),
        MonthBarChart(
          bars: bars,
          value: (value, {required axis}) =>
              axis ? formats.axisPercent(value) : formats.shortPercent(value),
        ),
        const SizedBox(height: 4),
        ChartLegend(
          items: [
            (
              scheme.tertiary,
              "Saved ÷ the previous month's net pay, one-offs left out",
              false,
            ),
          ],
        ),
      ],
    );
  }
}
