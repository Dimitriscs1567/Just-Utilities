import '../shared/finance_currency.dart';
import '../shared/year_month.dart';

/// A rent: so much a month in its [currency], from its [firstMonth] to its
/// [lastMonth] (or on and on), each month due from its 1st. Its payments
/// fill its months oldest first, and it can change from a month on (a
/// `RentChange`).
class Rent {
  const Rent({
    this.id,
    required this.uuid,
    required this.name,
    required this.currency,
    required this.firstMonth,
    this.lastMonth,
    required this.amount,
  });

  /// The rent the database's `rents` store keeps under [id].
  factory Rent.fromJson(int id, Map<String, Object?> json) => Rent(
    id: id,
    uuid: json['uuid']! as String,
    name: json['name']! as String,
    currency: FinanceCurrency.fromCode(json['currency'])!,
    firstMonth: YearMonth.parse(json['firstMonth']! as String),
    lastMonth: switch (json['lastMonth']) {
      final String month => YearMonth.parse(month),
      _ => null,
    },
    amount: (json['amount']! as num).toDouble(),
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final String name;

  /// What its rent and changes are in; a payment in the other currency is
  /// saved converted into it. It can't change once it has payments.
  final FinanceCurrency currency;

  /// The first month it's due.
  final YearMonth firstMonth;

  /// The last month it's due; null while it goes on, a new month coming on
  /// each 1st.
  final YearMonth? lastMonth;

  /// The rent a month from [firstMonth] until its first change; above 0.
  final double amount;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'name': name,
    'currency': currency.code,
    'firstMonth': firstMonth.toString(),
    'lastMonth': lastMonth?.toString(),
    'amount': amount,
  };

  Rent copyWith({int? id}) => Rent(
    id: id ?? this.id,
    uuid: uuid,
    name: name,
    currency: currency,
    firstMonth: firstMonth,
    lastMonth: lastMonth,
    amount: amount,
  );

  @override
  bool operator ==(Object other) =>
      other is Rent &&
      other.id == id &&
      other.uuid == uuid &&
      other.name == name &&
      other.currency == currency &&
      other.firstMonth == firstMonth &&
      other.lastMonth == lastMonth &&
      other.amount == amount;

  @override
  int get hashCode =>
      Object.hash(id, uuid, name, currency, firstMonth, lastMonth, amount);

  @override
  String toString() =>
      'Rent($id, $name, $amount ${currency.code} from $firstMonth'
      '${lastMonth == null ? '' : ' to $lastMonth'})';
}
