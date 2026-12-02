import 'finance_currency.dart';
import 'fx_rates.dart';
import 'local_date.dart';

/// An amount converted into another currency at the ECB rate of a day,
/// saved with what it converts so later rates don't move it: a Rent payment
/// in its rent's other currency, a car's cost in the other one.
class EcbConversion {
  const EcbConversion({
    required this.amount,
    required this.rate,
    required this.date,
  });

  /// [amount] in [from] converted into [to] with [rates] (the ECB's of the
  /// day), to the cent; null when a rate is missing.
  static EcbConversion? of(
    double amount,
    FinanceCurrency from,
    FinanceCurrency to,
    FxRates rates,
  ) {
    final rate = convertMoney(1, from.code, to.code, rates);
    if (rate == null || rate <= 0) return null;
    return EcbConversion(
      amount: _cents(amount * rate),
      rate: rate,
      date: rates.date,
    );
  }

  /// In the currency converted into, to the cent.
  final double amount;

  /// How much of the currency converted into one of the converted one
  /// buys.
  final double rate;

  /// The day of the ECB's rate: the day asked for, or the working day
  /// before it when that has none (a weekend, a holiday, or a day whose
  /// rates weren't out yet).
  final LocalDate date;

  /// [value] (in the converted currency) at the same rate.
  EcbConversion withAmount(double value) =>
      EcbConversion(amount: _cents(value * rate), rate: rate, date: date);

  /// How much of the other currency a euro buys at this rate, for "1 € =
  /// 11.208 kr", when an amount in [from] converts between EUR and SEK.
  double perEuro(FinanceCurrency from) =>
      from == FinanceCurrency.eur ? rate : 1 / rate;

  static double _cents(double value) => (value * 100).roundToDouble() / 100;

  @override
  bool operator ==(Object other) =>
      other is EcbConversion &&
      other.amount == amount &&
      other.rate == rate &&
      other.date == date;

  @override
  int get hashCode => Object.hash(amount, rate, date);

  @override
  String toString() => 'EcbConversion($amount at $rate of $date)';
}
