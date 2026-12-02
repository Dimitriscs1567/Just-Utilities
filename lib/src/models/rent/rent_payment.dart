import '../shared/ecb_conversion.dart';
import '../shared/finance_currency.dart';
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
          final num converted => EcbConversion(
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
  final EcbConversion? conversion;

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
