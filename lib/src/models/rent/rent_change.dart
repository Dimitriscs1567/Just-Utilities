import '../shared/year_month.dart';

/// A rent's new amount from [month] on, until its next change; in the
/// rent's currency. A rent has at most one change a month, each after its
/// first month (whose rent is the rent's own amount).
class RentChange {
  const RentChange({
    this.id,
    required this.uuid,
    required this.rentId,
    required this.month,
    required this.amount,
  });

  /// The change the database's `rentChanges` store keeps under [id].
  factory RentChange.fromJson(int id, Map<String, Object?> json) => RentChange(
    id: id,
    uuid: json['uuid']! as String,
    rentId: json['rentId']! as int,
    month: YearMonth.parse(json['month']! as String),
    amount: (json['amount']! as num).toDouble(),
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int rentId;

  /// The first month of the new rent.
  final YearMonth month;

  /// The rent a month from [month] on; above 0.
  final double amount;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'rentId': rentId,
    'month': month.toString(),
    'amount': amount,
  };

  RentChange copyWith({int? id}) => RentChange(
    id: id ?? this.id,
    uuid: uuid,
    rentId: rentId,
    month: month,
    amount: amount,
  );

  @override
  bool operator ==(Object other) =>
      other is RentChange &&
      other.id == id &&
      other.uuid == uuid &&
      other.rentId == rentId &&
      other.month == month &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(id, uuid, rentId, month, amount);

  @override
  String toString() => 'RentChange($id, $amount from $month)';
}
