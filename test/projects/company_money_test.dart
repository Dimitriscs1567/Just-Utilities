import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/projects/company_money.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/utils/formatting.dart';

void main() {
  CompanyMoney money(
    FinanceCurrency own,
    FinanceCurrency picked, {
    double? factor = 1,
    String locale = 'en_US',
  }) => CompanyMoney(Formats(locale), own: own, picked: picked, factor: factor);

  const eur = FinanceCurrency.eur;
  const sek = FinanceCurrency.sek;

  test("in the company's own currency, amounts are as typed", () {
    final own = money(eur, eur);
    expect(own.needsRate, isFalse);
    expect(own.waiting, isFalse);
    expect(own.shown, eur);
    expect(own.amount(7000), '€7,000');
    expect(own.amount(112.5), '€112.50');
    expect(own.amount(0.4), '€0.40');
    expect(own.perHour(62.5), '€62.50/h');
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

  test("a converted amount that isn't nothing never says 0", () {
    final converted = money(sek, eur, factor: 1 / 11);
    expect(converted.amount(4), '€0.36');
    expect(converted.amount(6), '€1');
    expect(converted.amount(0), '€0');
  });

  test('an hour costs what it does to the cent', () {
    expect(money(eur, sek, factor: 11.238).perHour(50), 'kr561.90/h');
    expect(money(sek, eur, factor: 1 / 11).perHour(500), '€45.45/h');
    expect(money(eur, sek, factor: 11).perHour(60), 'kr660/h');
  });

  test('without the rate, everything stays in the own currency', () {
    final waiting = money(eur, sek, factor: null);
    expect(waiting.needsRate, isTrue);
    expect(waiting.waiting, isTrue);
    expect(waiting.shown, eur);
    expect(waiting.factor, 1);
    expect(waiting.amount(112.5), '€112.50');
    expect(waiting.perHour(50), '€50/h');
  });
}
