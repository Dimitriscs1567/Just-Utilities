import '../shared/year_month.dart';

/// The kilometers a car did in a month, with one decimal at most. A car has
/// at most one a month, from the month it was bought to this month.
class CarKm {
  const CarKm({
    this.id,
    required this.uuid,
    required this.carId,
    required this.month,
    required this.km,
  });

  /// The month the database's `carKm` store keeps under [id].
  factory CarKm.fromJson(int id, Map<String, Object?> json) => CarKm(
    id: id,
    uuid: json['uuid']! as String,
    carId: json['carId']! as int,
    month: YearMonth.parse(json['month']! as String),
    km: (json['km']! as num).toDouble(),
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int carId;
  final YearMonth month;

  /// 0 or more, with one decimal at most.
  final double km;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'carId': carId,
    'month': month.toString(),
    'km': km,
  };

  CarKm copyWith({int? id}) =>
      CarKm(id: id ?? this.id, uuid: uuid, carId: carId, month: month, km: km);

  @override
  bool operator ==(Object other) =>
      other is CarKm &&
      other.id == id &&
      other.uuid == uuid &&
      other.carId == carId &&
      other.month == month &&
      other.km == km;

  @override
  int get hashCode => Object.hash(id, uuid, carId, month, km);

  @override
  String toString() => 'CarKm($id, car $carId, $month: $km km)';
}
