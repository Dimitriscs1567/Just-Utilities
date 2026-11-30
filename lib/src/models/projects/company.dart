import '../shared/finance_currency.dart';

/// A company the user works for in Projects. Its projects' rates and prices
/// and its payments are all in its [currency].
class Company {
  const Company({
    this.id,
    required this.uuid,
    required this.name,
    required this.currency,
  });

  /// The company the database's `companies` store keeps under [id].
  factory Company.fromJson(int id, Map<String, Object?> json) => Company(
    id: id,
    uuid: json['uuid']! as String,
    name: json['name']! as String,
    currency: FinanceCurrency.fromCode(json['currency'])!,
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final String name;

  /// What its rates, prices and payments are in. Changing it relabels
  /// them; nothing is converted.
  final FinanceCurrency currency;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'name': name,
    'currency': currency.code,
  };

  Company copyWith({int? id}) =>
      Company(id: id ?? this.id, uuid: uuid, name: name, currency: currency);

  @override
  bool operator ==(Object other) =>
      other is Company &&
      other.id == id &&
      other.uuid == uuid &&
      other.name == name &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(id, uuid, name, currency);

  @override
  String toString() => 'Company($id, $name, ${currency.code})';
}
