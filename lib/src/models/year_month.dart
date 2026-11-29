import 'local_date.dart';

/// A calendar month, which a balance or a salary is for. Saved as
/// `yyyy-MM` (`2026-10`), which sorts in time order.
class YearMonth implements Comparable<YearMonth> {
  const YearMonth(this.year, this.month);

  /// The month [date] is in.
  factory YearMonth.of(LocalDate date) => YearMonth(date.year, date.month);

  /// Reads `yyyy-MM`; throws [FormatException] for anything else.
  factory YearMonth.parse(String value) {
    final match = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(value);
    final month = match == null ? 0 : int.parse(match[2]!);
    if (match == null || month < 1 || month > 12) {
      throw FormatException('Invalid month', value);
    }
    return YearMonth(int.parse(match[1]!), month);
  }

  final int year;

  /// 1 for January.
  final int month;

  /// The month [months] later (earlier when negative).
  YearMonth addMonths(int months) {
    final index = year * 12 + month - 1 + months;
    return YearMonth(index ~/ 12, index % 12 + 1);
  }

  /// How many months [other] comes after this one (negative when before).
  int monthsUntil(YearMonth other) =>
      other.year * 12 + other.month - (year * 12 + month);

  LocalDate get firstDay => LocalDate(year, month, 1);

  /// Day 0 of the next month is this month's last day.
  LocalDate get lastDay =>
      LocalDate(year, month, DateTime.utc(year, month + 1, 0).day);

  bool isBefore(YearMonth other) => compareTo(other) < 0;

  bool isAfter(YearMonth other) => compareTo(other) > 0;

  @override
  int compareTo(YearMonth other) =>
      year != other.year ? year.compareTo(other.year) : month - other.month;

  @override
  bool operator ==(Object other) =>
      other is YearMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
}
