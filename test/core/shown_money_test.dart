import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/shown_money.dart';
import 'package:just_utilities/src/utils/formatting.dart';

void main() {
  ShownMoney money(
    FinanceCurrency own,
    FinanceCurrency picked, {
    double? factor = 1,
    String locale = 'en_US',
  }) => ShownMoney(Formats(locale), own: own, picked: picked, factor: factor);

  const eur = FinanceCurrency.eur;
  const sek = FinanceCurrency.sek;

  test('in their own currency, amounts are as typed', () {
    final own = money(eur, eur);
    expect(own.needsRate, isFalse);
    expect(own.waiting, isFalse);
    expect(own.shown, eur);
    expect(own.amount(7000), '€7,000');
    expect(own.amount(112.5), '€112.50');
    expect(own.amount(0.4), '€0.40');
    expect(own.exact(62.5), '€62.50');
  });

  test('in the other one they are converted, in whole units', () {
    final converted = money(eur, sek, factor: 11.238);
    expect(converted.needsRate, isTrue);
    expect(converted.waiting, isFalse);
    expect(converted.shown, sek);
    expect(converted.amount(7000), 'kr78,666');
    expect(converted.amount(112.5), 'kr1,264');
    expect(converted.amount(0), 'kr0');
    expect(
      money(eur, sek, factor: 11.238, locale: 'sv_SE').amount(7000),
      '78\u00A0666\u00A0kr',
    );
  });

  test('what is in the shown currency already is written the same way', () {
    final converted = money(eur, sek, factor: 11.238);
    expect(converted.converted(1264.3), 'kr1,264');
    expect(converted.converted(0.3), 'kr0.30');
  });

  test("a converted amount that isn't nothing never says 0", () {
    final converted = money(sek, eur, factor: 1 / 11);
    expect(converted.amount(4), '€0.36');
    expect(converted.amount(6), '€1');
    expect(converted.amount(0), '€0');
  });

  test('an exact amount is to the cent when it is converted too', () {
    expect(money(eur, sek, factor: 11.238).exact(50), 'kr561.90');
    expect(money(sek, eur, factor: 1 / 11).exact(500), '€45.45');
    expect(money(eur, sek, factor: 11).exact(60), 'kr660');
  });

  test('without the rate, everything stays in its own currency', () {
    final waiting = money(eur, sek, factor: null);
    expect(waiting.needsRate, isTrue);
    expect(waiting.waiting, isTrue);
    expect(waiting.shown, eur);
    expect(waiting.factor, 1);
    expect(waiting.amount(112.5), '€112.50');
    expect(waiting.exact(50), '€50');
  });
}
