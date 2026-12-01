import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/chart_period.dart';
import '../../../models/shared/dated_amounts.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import 'date_line_chart.dart';
import 'month_bar_chart.dart';
import 'period_line.dart';

/// The months a monthly chart shows: from the period's start (or the first
/// month with something in [events]) to this month; null when there's
/// nothing to show.
(YearMonth, YearMonth)? chartMonths(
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

/// Money of each month of the period ([events]: what was earned, paid, or
/// due); above it, the period's total and a month on average.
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
    final months = chartMonths(events, period, ref);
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
