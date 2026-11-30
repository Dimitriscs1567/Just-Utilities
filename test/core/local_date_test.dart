import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';

void main() {
  test('parses and prints ISO dates', () {
    final date = LocalDate.parse('2026-03-09');

    expect(date, const LocalDate(2026, 3, 9));
    expect(date.toString(), '2026-03-09');
  });

  test('rejects text that is not a real date', () {
    expect(() => LocalDate.parse('2026-02-30'), throwsFormatException);
    expect(() => LocalDate.parse('2026-1'), throwsFormatException);
    expect(() => LocalDate.parse('a-b-c'), throwsFormatException);
  });

  test('adds days across months, years and leap days', () {
    const date = LocalDate(2028, 2, 28);

    expect(date.addDays(1), const LocalDate(2028, 2, 29));
    expect(date.addDays(2), const LocalDate(2028, 3, 1));
    expect(
      const LocalDate(2025, 12, 31).addDays(1),
      const LocalDate(2026, 1, 1),
    );
    expect(
      const LocalDate(2025, 6, 30).addDays(-7),
      const LocalDate(2025, 6, 23),
    );
  });

  test('counts days and orders dates', () {
    const a = LocalDate(2025, 6, 30);
    const b = LocalDate(2026, 11, 28);

    expect(a.daysUntil(b), 516);
    expect(b.daysUntil(a), -516);
    expect(a.isBefore(b), isTrue);
    expect(b.isAfter(a), isTrue);
    expect([b, a]..sort(), [a, b]);
  });
}
