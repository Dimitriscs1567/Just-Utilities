import '../shared/finance_currency.dart';
import '../shared/fx_rates.dart';
import '../shared/local_date.dart';

/// Money paid for a rent, in EUR or SEK. One in the rent's other currency
/// is saved with its [conversion] into the rent's currency, at the ECB rate
/// of its date, so later rates don't move it. A rent's payments are added
/// up (in its currency) and fill its months oldest first.
class RentPayment {
  const RentPayment({
    this.id,
    required this.uuid,
    required this.rentId,
    required this.date,
    required this.amount,
    required this.currency,
    this.conversion,
  });

  /// The payment the database's `rentPayments` store keeps under [id].
  factory RentPayment.fromJson(int id, Map<String, Object?> json) =>
      RentPayment(
        id: id,
        uuid: json['uuid']! as String,
        rentId: json['rentId']! as int,
        date: LocalDate.parse(json['date']! as String),
        amount: (json['amount']! as num).toDouble(),
        currency: FinanceCurrency.fromCode(json['currency'])!,
        conversion: switch (json['converted']) {
          final num converted => RentConversion(
            amount: converted.toDouble(),
            rate: (json['rate']! as num).toDouble(),
            date: LocalDate.parse(json['rateDate']! as String),
          ),
          _ => null,
        },
      );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int rentId;
  final LocalDate date;

  /// Above 0, in [currency].
  final double amount;
  final FinanceCurrency currency;

  /// [amount] in the rent's currency, when [currency] isn't the rent's;
  /// null when it is.
  final RentConversion? conversion;

  /// What it pays of its rent, in the rent's currency.
  double get inRent => conversion?.amount ?? amount;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'rentId': rentId,
    'date': date.toString(),
    'amount': amount,
    'currency': currency.code,
    'converted': conversion?.amount,
    'rate': conversion?.rate,
    'rateDate': conversion?.date.toString(),
  };

  RentPayment copyWith({int? id}) => RentPayment(
    id: id ?? this.id,
    uuid: uuid,
    rentId: rentId,
    date: date,
    amount: amount,
    currency: currency,
    conversion: conversion,
  );

  @override
  bool operator ==(Object other) =>
      other is RentPayment &&
      other.id == id &&
      other.uuid == uuid &&
      other.rentId == rentId &&
      other.date == date &&
      other.amount == amount &&
      other.currency == currency &&
      other.conversion == conversion;

  @override
  int get hashCode =>
      Object.hash(id, uuid, rentId, date, amount, currency, conversion);

  @override
  String toString() =>
      'RentPayment($id, $date, $amount ${currency.code}'
      '${conversion == null ? '' : ' = ${conversion!.amount}'})';
}

/// A payment's amount in its rent's currency at the ECB rate of its date,
/// saved with it.
class RentConversion {
  const RentConversion({
    required this.amount,
    required this.rate,
    required this.date,
  });

  /// [amount] in [from] converted into [to] with [rates] (the ECB's of the
  /// payment's date), to the cent; null when a rate is missing.
  static RentConversion? of(
    double amount,
    FinanceCurrency from,
    FinanceCurrency to,
    FxRates rates,
  ) {
    final rate = convertMoney(1, from.code, to.code, rates);
    if (rate == null || rate <= 0) return null;
    return RentConversion(
      amount: _cents(amount * rate),
      rate: rate,
      date: rates.date,
    );
  }

  /// In the rent's currency, to the cent.
  final double amount;

  /// How much of the rent's currency one of the payment's buys.
  final double rate;

  /// The day of the ECB's rate: the payment's date, or the working day
  /// before it when that has none (a weekend, a holiday, or a day whose
  /// rates weren't out yet).
  final LocalDate date;

  /// [paid] (in the payment's currency) at the same rate.
  RentConversion withAmount(double paid) =>
      RentConversion(amount: _cents(paid * rate), rate: rate, date: date);

  /// How much of the other currency a euro buys at this rate, for "1 € =
  /// 11.208 kr", when a payment in [paymentCurrency] converts between EUR
  /// and SEK.
  double perEuro(FinanceCurrency paymentCurrency) =>
      paymentCurrency == FinanceCurrency.eur ? rate : 1 / rate;

  static double _cents(double value) => (value * 100).roundToDouble() / 100;

  @override
  bool operator ==(Object other) =>
      other is RentConversion &&
      other.amount == amount &&
      other.rate == rate &&
      other.date == date;

  @override
  int get hashCode => Object.hash(amount, rate, date);
}
