import '../shared/local_date.dart';

/// A set of tyres put on a car on a day; the set on before comes off then.
/// A car has at most one fitting a day, none before it was bought. When it
/// isn't on a month's 1st, it says how many km the car did that month
/// before it ([kmBefore]), on the set that came off; the rest of the
/// month's km go to the set put on.
class TyreFitting {
  const TyreFitting({
    this.id,
    required this.uuid,
    required this.carId,
    required this.tyreId,
    required this.date,
    this.kmBefore = 0,
  });

  /// The fitting the database's `carFittings` store keeps under [id].
  factory TyreFitting.fromJson(int id, Map<String, Object?> json) =>
      TyreFitting(
        id: id,
        uuid: json['uuid']! as String,
        carId: json['carId']! as int,
        tyreId: json['tyreId']! as int,
        date: LocalDate.parse(json['date']! as String),
        kmBefore: (json['kmBefore']! as num).toDouble(),
      );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int carId;

  /// The set put on (a set of [carId]).
  final int tyreId;
  final LocalDate date;

  /// The km the car did in [date]'s month before it, 0 or more, with one
  /// decimal at most; 0 on a month's 1st and on the day the car was bought.
  final double kmBefore;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'carId': carId,
    'tyreId': tyreId,
    'date': date.toString(),
    'kmBefore': kmBefore,
  };

  TyreFitting copyWith({int? id}) => TyreFitting(
    id: id ?? this.id,
    uuid: uuid,
    carId: carId,
    tyreId: tyreId,
    date: date,
    kmBefore: kmBefore,
  );

  @override
  bool operator ==(Object other) =>
      other is TyreFitting &&
      other.id == id &&
      other.uuid == uuid &&
      other.carId == carId &&
      other.tyreId == tyreId &&
      other.date == date &&
      other.kmBefore == kmBefore;

  @override
  int get hashCode => Object.hash(id, uuid, carId, tyreId, date, kmBefore);

  @override
  String toString() =>
      'TyreFitting($id, car $carId, tyres $tyreId on $date, '
      '$kmBefore km before)';
}
