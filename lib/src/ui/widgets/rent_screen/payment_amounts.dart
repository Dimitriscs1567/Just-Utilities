import '../../../models/rent/rent_payment.dart';
import '../../../models/shared/shown_money.dart';
import '../../../utils/formatting.dart';

/// A payment's amount as its row and its delete question show it: exactly
/// what was paid when it was made in the currency shown ("€850"), else what
/// it comes to in that currency ("€872"). One that was converted into its
/// rent's currency has both when that's the one shown: "€850 = kr9,471".
String paymentAmount(Formats formats, RentPayment payment, ShownMoney money) {
  final paid = formats.amount(payment.amount, payment.currency.code);
  if (payment.currency == money.shown) return paid;
  final comesTo = money.amount(payment.inRent);
  return payment.conversion == null ? comesTo : '$paid = $comesTo';
}

/// [payments] added up as their rows show them: to the cent, or in whole
/// units when today's rate converts some of them.
String paymentsTotal(
  Formats formats,
  List<RentPayment> payments,
  ShownMoney money,
) {
  var total = 0.0;
  var converted = false;
  for (final payment in payments) {
    if (payment.currency == money.shown) {
      total += payment.amount;
    } else {
      total += payment.inRent * money.factor;
      converted = money.shown != money.own;
    }
  }
  return converted
      ? money.converted(total)
      : formats.amount(total, money.shown.code);
}
