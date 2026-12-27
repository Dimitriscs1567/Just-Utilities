import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/ecb_conversion.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/shared/shown_money.dart';
import 'package:just_utilities/src/ui/widgets/rent_screen/payment_amounts.dart';
import 'package:just_utilities/src/utils/formatting.dart';

import '../support/rent_seed.dart';

void main() {
  const eur = FinanceCurrency.eur;
  const sek = FinanceCurrency.sek;
  final formats = Formats('en_US');

  /// A rent in kronor, today's rate being 11 kr a euro.
  ShownMoney shown(FinanceCurrency picked, {bool waiting = false}) =>
      ShownMoney(
        formats,
        own: sek,
        picked: picked,
        factor: waiting
            ? null
            : picked == sek
            ? 1
            : 1 / 11,
      );

  final inKronor = rentPayment(1, '2026-10-05', 4950);
  // Saved at 11.20 kr a euro.
  final inEuros = rentPayment(
    1,
    '2026-10-20',
    100.5,
    currency: eur,
    conversion: EcbConversion(
      amount: 1125.6,
      rate: 11.2,
      date: LocalDate.parse('2026-10-20'),
    ),
  );

  test("in the rent's currency, one made in the other has both amounts", () {
    final money = shown(sek);
    expect(paymentAmount(formats, inKronor, money), 'kr4,950');
    expect(paymentAmount(formats, inEuros, money), '€100.50 = kr1,125.60');
    expect(paymentsTotal(formats, [inKronor, inEuros], money), 'kr6,075.60');
  });

  test('in the other one, a payment made in it is what was paid', () {
    final money = shown(eur);
    expect(paymentAmount(formats, inKronor, money), '€450');
    expect(paymentAmount(formats, inEuros, money), '€100.50');
  });

  test("a month's total adds up what its rows show", () {
    final money = shown(eur);
    // To the cent while nothing in it is converted at today's rate.
    expect(paymentsTotal(formats, [inEuros], money), '€100.50');
    expect(paymentsTotal(formats, [inEuros, inEuros], money), '€201');
    expect(paymentsTotal(formats, [inKronor], money), '€450');
    expect(paymentsTotal(formats, [inKronor, inEuros], money), '€551');
    expect(paymentsTotal(formats, [inEuros, inKronor], money), '€551');
  });

  test('without the rate, they are as they were saved', () {
    final money = shown(eur, waiting: true);
    expect(paymentAmount(formats, inKronor, money), 'kr4,950');
    expect(paymentAmount(formats, inEuros, money), '€100.50 = kr1,125.60');
    expect(paymentsTotal(formats, [inKronor, inEuros], money), 'kr6,075.60');
  });
}
