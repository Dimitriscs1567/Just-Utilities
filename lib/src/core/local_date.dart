/// A calendar date without a time of day or time zone, e.g. a purchase date.
///
/// Arithmetic runs on UTC dates, so daylight-saving changes never shift a
/// day. [toString] is the ISO format (`2026-11-25`), which also sorts
/// chronologically as text.
class LocalDate implements Comparable<LocalDate> {
  const LocalDate(this.year, this.month, this.day);

  factory LocalDate.fromDateTime(DateTime dateTime) =>
      LocalDate(dateTime.year, dateTime.month, dateTime.day);

  /// Today on the device's clock.
  factory LocalDate.today() => LocalDate.fromDateTime(DateTime.now());

  /// Parses an ISO calendar date (`yyyy-MM-dd`).
  factory LocalDate.parse(String value) {
    final parts = value.split('-');
    final numbers = parts.map(int.tryParse).toList();
    if (parts.length != 3 || numbers.contains(null)) {
      throw FormatException('Invalid date', value);
    }
    final date = LocalDate(numbers[0]!, numbers[1]!, numbers[2]!);
    if (date.addDays(0) != date) {
      throw FormatException('Invalid date', value);
    }
    return date;
  }

  final int year;
  final int month;
  final int day;

  /// Midnight UTC at the start of this date.
  DateTime get startUtc => DateTime.utc(year, month, day);

  LocalDate addDays(int days) {
    final utc = DateTime.utc(year, month, day + days);
    return LocalDate(utc.year, utc.month, utc.day);
  }

  /// Whole days from this date to [other]; negative when [other] is earlier.
  int daysUntil(LocalDate other) => other.startUtc.difference(startUtc).inDays;

  bool isBefore(LocalDate other) => compareTo(other) < 0;

  bool isAfter(LocalDate other) => compareTo(other) > 0;

  @override
  int compareTo(LocalDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      other is LocalDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
