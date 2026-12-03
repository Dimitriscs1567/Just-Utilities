/// The seasons a set of tyres is for.
enum TyreKind {
  summer('Summer', 'summer'),
  winter('Winter', 'winter'),
  allYear('All-year', 'all-year');

  const TyreKind(this.title, this.label);

  /// Its name on its own: "All-year".
  final String title;

  /// Its name in a sentence: "the all-year tyres".
  final String label;
}

/// A set of tyres of a car: its kind, name and dimension, and the km it had
/// done before it was added here. It's on the car from each of its
/// fittings (`TyreFitting`) until the next fitting of the car, and its km
/// are its share of the car's months while it's on. The newest set of a
/// kind is the car's current one; the older ones are past tyres.
class TyreSet {
  const TyreSet({
    this.id,
    required this.uuid,
    required this.carId,
    required this.kind,
    required this.name,
    required this.dimension,
    this.earlierKm = 0,
  });

  /// The set the database's `carTyres` store keeps under [id].
  factory TyreSet.fromJson(int id, Map<String, Object?> json) => TyreSet(
    id: id,
    uuid: json['uuid']! as String,
    carId: json['carId']! as int,
    kind: TyreKind.values.byName(json['kind']! as String),
    name: json['name']! as String,
    dimension: json['dimension']! as String,
    earlierKm: (json['earlierKm']! as num).toDouble(),
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int carId;
  final TyreKind kind;

  /// What the tyres are: Michelin Primacy 4.
  final String name;

  /// As written on them: 205/55 R16 91V.
  final String dimension;

  /// The km they did before they were added here (already done), 0 or
  /// more, with one decimal at most.
  final double earlierKm;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'carId': carId,
    'kind': kind.name,
    'name': name,
    'dimension': dimension,
    'earlierKm': earlierKm,
  };

  TyreSet copyWith({int? id}) => TyreSet(
    id: id ?? this.id,
    uuid: uuid,
    carId: carId,
    kind: kind,
    name: name,
    dimension: dimension,
    earlierKm: earlierKm,
  );

  @override
  bool operator ==(Object other) =>
      other is TyreSet &&
      other.id == id &&
      other.uuid == uuid &&
      other.carId == carId &&
      other.kind == kind &&
      other.name == name &&
      other.dimension == dimension &&
      other.earlierKm == earlierKm;

  @override
  int get hashCode =>
      Object.hash(id, uuid, carId, kind, name, dimension, earlierKm);

  @override
  String toString() => 'TyreSet($id, ${kind.name}, $name, $dimension)';
}
