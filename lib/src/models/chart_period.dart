import 'local_date.dart';

/// How far back a chart reaches.
enum ChartPeriod {
  month1('1M', 'Past month'),
  month3('3M', 'Past 3 months'),
  month6('6M', 'Past 6 months'),
  ytd('YTD', 'This year'),
  year1('1Y', 'Past year'),
  all('All', 'Since your first buy');

  const ChartPeriod(this.label, this.span);

  /// Its name in the chart's period menu: 6M.
  final String label;

  /// The days it covers, in words: "Past 6 months".
  final String span;

  /// The first day it shows; null for everything.
  LocalDate? start(LocalDate today) {
    DateTime monthsBack(int months) =>
        DateTime.utc(today.year, today.month - months, today.day);
    final start = switch (this) {
      month1 => monthsBack(1),
      month3 => monthsBack(3),
      month6 => monthsBack(6),
      ytd => DateTime.utc(today.year),
      year1 => DateTime.utc(today.year - 1, today.month, today.day),
      all => null,
    };
    return start == null ? null : LocalDate.fromDateTime(start);
  }
}
