import 'local_date.dart';
import 'year_month.dart';

/// A date and an amount (hours or money) that happened on it.
typedef DatedAmount = (LocalDate, double);

/// The running total of [events] from [from] (null: from the first event)
/// to [today], as a line of steps: on each day it changes, the total of the
/// day before and of the day, and at the end today's. Events before [from]
/// make its starting total. Empty without events.
List<DatedAmount> runningTotal(
  List<DatedAmount> events, {
  required LocalDate? from,
  required LocalDate today,
}) {
  if (events.isEmpty) return const [];
  final byDay = <LocalDate, double>{};
  for (final (date, amount) in events) {
    byDay[date] = (byDay[date] ?? 0) + amount;
  }
  final days = [...byDay.keys]..sort();
  final start = from ?? days.first.addDays(-1);
  var total = 0.0;
  for (final day in days) {
    if (day.isBefore(start)) total += byDay[day]!;
  }
  final points = <DatedAmount>[(start, total)];
  for (final day in days) {
    if (day.isBefore(start) || day.isAfter(today)) continue;
    final dayBefore = day.addDays(-1);
    if (dayBefore.isAfter(points.last.$1)) points.add((dayBefore, total));
    total += byDay[day]!;
    if (day == points.last.$1) {
      points.last = (day, total);
    } else {
      points.add((day, total));
    }
  }
  if (today.isAfter(points.last.$1)) points.add((today, total));
  return points;
}

/// [events] added up by month, for every month from [first] to [last] (0
/// for a month without any).
List<(YearMonth, double)> monthlyTotals(
  List<DatedAmount> events,
  YearMonth first,
  YearMonth last,
) {
  final byMonth = <YearMonth, double>{};
  for (final (date, amount) in events) {
    final month = YearMonth.of(date);
    byMonth[month] = (byMonth[month] ?? 0) + amount;
  }
  return [
    for (var month = first; !month.isAfter(last); month = month.addMonths(1))
      (month, byMonth[month] ?? 0),
  ];
}

/// [events] from [from] on (null: all) added up.
double totalFrom(List<DatedAmount> events, LocalDate? from) {
  var total = 0.0;
  for (final (date, amount) in events) {
    if (from == null || !date.isBefore(from)) total += amount;
  }
  return total;
}
