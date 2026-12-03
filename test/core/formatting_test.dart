import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/utils/formatting.dart';

const nbsp = ' ';

void main() {
  group('numbers follow the region', () {
    final en = Formats('en_US');
    final el = Formats('el_GR');
    final sv = Formats('sv_SE');

    test('amounts with their currency', () {
      expect(en.money(8955.06, 'EUR'), '€8,955.06');
      expect(el.money(8955.06, 'EUR'), '8.955,06$nbsp€');
      expect(sv.money(8955.06, 'EUR'), '8${nbsp}955,06$nbsp€');
      expect(en.money(141.06, 'USD'), r'$141.06');
      expect(el.currencySymbol('EUR'), '€');
    });

    test('signs in front, with a real minus', () {
      expect(en.signedMoney(762.49, 'EUR'), '+€762.49');
      expect(en.signedMoney(-762.49, 'EUR'), '−€762.49');
      expect(el.signedMoney(-762.49, 'EUR'), '−762,49$nbsp€');
      expect(en.signedMoney(0, 'EUR'), '€0.00');
      expect(en.signedPercent(0.0931), '+9.31%');
      expect(el.signedPercent(-0.0235), '−2,35%');
      expect(sv.percent(0.0931), '9,31$nbsp%');
    });

    test('km have their one decimal only when they have one', () {
      expect(en.km(1480), '1,480 km');
      expect(en.km(1480.5), '1,480.5 km');
      expect(en.km(1344.4888888888888), '1,344.5 km');
      expect(en.km(1480.04), '1,480 km');
      expect(en.km(0.3), '0.3 km');
      expect(el.km(1480.5), '1.480,5 km');
      expect(sv.km(1480.5), '1${nbsp}480,5 km');
      expect(en.input(1480.5), '1480.5');
      expect(el.input(1480.5), '1480,5');
    });

    test('shares keep up to 8 decimals; form fields have no grouping', () {
      expect(en.shares(69.42986965), '69.42986965');
      expect(el.shares(69.42986965), '69,42986965');
      expect(el.shares(1234.5), '1.234,5');
      expect(el.input(1234.5), '1234,5');
      expect(en.input(530.92), '530.92');
    });
  });

  group('dates and times are English', () {
    final f = Formats('el_GR');
    final now = DateTime(2026, 11, 28, 10);

    test('dates', () {
      expect(f.date(const LocalDate(2026, 11, 25)), '25 Nov 2026');
    });

    test('when something happened', () {
      expect(
        f.when(DateTime(2026, 11, 28, 9, 14), now: now, use24h: true),
        'today 09:14',
      );
      expect(
        f.when(DateTime(2026, 11, 27, 17, 36), now: now, use24h: true),
        'yesterday 17:36',
      );
      expect(
        f.when(DateTime(2026, 11, 20, 17, 36), now: now, use24h: true),
        '20 Nov 17:36',
      );
      expect(
        f.when(DateTime(2026, 11, 28, 9, 14), now: now, use24h: false),
        contains('9:14'),
      );
    });

    test('which session a change belongs to', () {
      expect(f.session(DateTime(2026, 11, 28, 9), now: now), 'today');
      expect(f.session(DateTime(2026, 11, 27, 17), now: now), 'yesterday');
      expect(f.session(DateTime(2026, 11, 25, 17), now: now), 'on Wed');
      expect(f.session(DateTime(2026, 11, 2, 17), now: now), 'on 2 Nov');
    });
  });

  test('typed numbers take a point or a comma', () {
    expect(parseDecimal('530.92'), 530.92);
    expect(parseDecimal('530,92'), 530.92);
    expect(parseDecimal(' 4.19981805 '), 4.19981805);
    expect(parseDecimal('1.234,56'), 1234.56);
    expect(parseDecimal('1,234.56'), 1234.56);
    expect(parseDecimal('1 234,56'), 1234.56);
    expect(parseDecimal('1.234.567'), 1234567);
    expect(parseDecimal('.5'), 0.5);
    expect(parseDecimal('5.'), 5);
    expect(parseDecimal(''), isNull);
    expect(parseDecimal('-5'), isNull);
    expect(parseDecimal('1,2,3.4.5'), isNull);
    expect(parseDecimal('1e5'), isNull);
  });
}
