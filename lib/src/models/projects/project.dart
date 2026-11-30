import '../shared/local_date.dart';

/// A project the user does for a company, billed by the hour ([rate]) or
/// at a fixed price ([fixedPrice]): exactly one of them is set, in the
/// company's currency. The company's payments fill its projects in the
/// order they [start]ed.
class Project {
  const Project({
    this.id,
    required this.uuid,
    required this.companyId,
    required this.name,
    required this.start,
    this.rate,
    this.fixedPrice,
  }) : assert((rate == null) != (fixedPrice == null), 'a rate or a price');

  /// The project the database's `projects` store keeps under [id].
  factory Project.fromJson(int id, Map<String, Object?> json) => Project(
    id: id,
    uuid: json['uuid']! as String,
    companyId: json['companyId']! as int,
    name: json['name']! as String,
    start: LocalDate.parse(json['start']! as String),
    rate: (json['rate'] as num?)?.toDouble(),
    fixedPrice: (json['fixedPrice'] as num?)?.toDouble(),
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int companyId;
  final String name;

  /// When it started: the company's payments fill its projects in this
  /// order, and a fixed price is owed from it.
  final LocalDate start;

  /// What an hour costs; null for a fixed-price project.
  final double? rate;

  /// The agreed price; null for a project billed by the hour.
  final double? fixedPrice;

  bool get hourly => rate != null;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'companyId': companyId,
    'name': name,
    'start': start.toString(),
    'rate': rate,
    'fixedPrice': fixedPrice,
  };

  Project copyWith({int? id}) => Project(
    id: id ?? this.id,
    uuid: uuid,
    companyId: companyId,
    name: name,
    start: start,
    rate: rate,
    fixedPrice: fixedPrice,
  );

  @override
  bool operator ==(Object other) =>
      other is Project &&
      other.id == id &&
      other.uuid == uuid &&
      other.companyId == companyId &&
      other.name == name &&
      other.start == start &&
      other.rate == rate &&
      other.fixedPrice == fixedPrice;

  @override
  int get hashCode =>
      Object.hash(id, uuid, companyId, name, start, rate, fixedPrice);

  @override
  String toString() =>
      'Project($id, $name, from $start, '
      '${hourly ? '$rate an hour' : 'fixed $fixedPrice'})';
}
