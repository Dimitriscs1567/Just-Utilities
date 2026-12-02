import '../shared/ecb_conversion.dart';
import '../shared/finance_currency.dart';
import '../shared/local_date.dart';

/// A car: its name, licence plate, the day it was bought and what it cost,
/// in EUR or SEK. The cost is saved with its [conversion] into the other
/// currency at the ECB rate of the purchase date, so the totals in either
/// currency never move. Its kilometers, tyres and fittings name it by id.
class Car {
  const Car({
    this.id,
    required this.uuid,
    required this.name,
    required this.plate,
    required this.bought,
    required this.cost,
    required this.currency,
    required this.conversion,
  });

  /// The car the database's `cars` store keeps under [id].
  factory Car.fromJson(int id, Map<String, Object?> json) => Car(
    id: id,
    uuid: json['uuid']! as String,
    name: json['name']! as String,
    plate: json['plate']! as String,
    bought: LocalDate.parse(json['bought']! as String),
    cost: (json['cost']! as num).toDouble(),
    currency: FinanceCurrency.fromCode(json['currency'])!,
    conversion: EcbConversion(
      amount: (json['converted']! as num).toDouble(),
      rate: (json['rate']! as num).toDouble(),
      date: LocalDate.parse(json['rateDate']! as String),
    ),
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final String name;

  /// The licence plate, as typed: KJL 47P.
  final String plate;

  /// The day it was bought: its first month of kilometers, and the earliest
  /// a set of tyres can be fitted.
  final LocalDate bought;

  /// What it cost, above 0, in [currency].
  final double cost;
  final FinanceCurrency currency;

  /// [cost] in [currency]'s other one, at the ECB rate of [bought].
  final EcbConversion conversion;

  /// Its cost in [currency]: as typed, or as converted at its purchase
  /// date's rate.
  double costIn(FinanceCurrency currency) =>
      currency == this.currency ? cost : conversion.amount;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'name': name,
    'plate': plate,
    'bought': bought.toString(),
    'cost': cost,
    'currency': currency.code,
    'converted': conversion.amount,
    'rate': conversion.rate,
    'rateDate': conversion.date.toString(),
  };

  Car copyWith({int? id}) => Car(
    id: id ?? this.id,
    uuid: uuid,
    name: name,
    plate: plate,
    bought: bought,
    cost: cost,
    currency: currency,
    conversion: conversion,
  );

  @override
  bool operator ==(Object other) =>
      other is Car &&
      other.id == id &&
      other.uuid == uuid &&
      other.name == name &&
      other.plate == plate &&
      other.bought == bought &&
      other.cost == cost &&
      other.currency == currency &&
      other.conversion == conversion;

  @override
  int get hashCode =>
      Object.hash(id, uuid, name, plate, bought, cost, currency, conversion);

  @override
  String toString() =>
      'Car($id, $name, $plate, $bought, $cost ${currency.code} = '
      '${conversion.amount} ${currency.other.code})';
}
