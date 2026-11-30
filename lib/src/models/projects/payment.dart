import '../shared/local_date.dart';

/// Money a company paid the user, in the company's currency. A company's
/// payments are added up and fill its projects in the order they started.
class Payment {
  const Payment({
    this.id,
    required this.uuid,
    required this.companyId,
    required this.date,
    required this.amount,
  });

  /// The payment the database's `payments` store keeps under [id].
  factory Payment.fromJson(int id, Map<String, Object?> json) => Payment(
    id: id,
    uuid: json['uuid']! as String,
    companyId: json['companyId']! as int,
    date: LocalDate.parse(json['date']! as String),
    amount: (json['amount']! as num).toDouble(),
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int companyId;
  final LocalDate date;

  /// Above 0.
  final double amount;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'companyId': companyId,
    'date': date.toString(),
    'amount': amount,
  };

  Payment copyWith({int? id}) => Payment(
    id: id ?? this.id,
    uuid: uuid,
    companyId: companyId,
    date: date,
    amount: amount,
  );

  @override
  bool operator ==(Object other) =>
      other is Payment &&
      other.id == id &&
      other.uuid == uuid &&
      other.companyId == companyId &&
      other.date == date &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(id, uuid, companyId, date, amount);

  @override
  String toString() => 'Payment($id, $date, $amount)';
}
