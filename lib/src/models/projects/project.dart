import '../shared/local_date.dart';

/// A project the user does for a company, billed by the hour ([rate]) or
/// at a fixed price ([fixedPrice]): exactly one of them is set, in the
/// company's currency. One that's paid in full can be [archived].
class Project {
  const Project({
    this.id,
    required this.uuid,
    required this.companyId,
    required this.name,
    required this.start,
    this.rate,
    this.fixedPrice,
    this.archived,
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
    archived: switch (json['archived']) {
      final String date => LocalDate.parse(date),
      _ => null,
    },
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int companyId;
  final String name;

  /// When it started: a payment goes to the company's oldest projects first
  /// when the user doesn't pick any, and a fixed price is owed from it.
  final LocalDate start;

  /// What an hour costs; null for a fixed-price project.
  final double? rate;

  /// The agreed price; null for a project billed by the hour.
  final double? fixedPrice;

  /// The day it was archived; null while it's open. An archived project
  /// still counts in every total and chart, but nothing about it changes
  /// until it's unarchived: not itself, its hours or its payments, and it
  /// gets no more of either.
  final LocalDate? archived;

  bool get hourly => rate != null;

  bool get isArchived => archived != null;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'companyId': companyId,
    'name': name,
    'start': start.toString(),
    'rate': rate,
    'fixedPrice': fixedPrice,
    'archived': archived?.toString(),
  };

  Project copyWith({int? id}) => _copy(id: id ?? this.id, archived: archived);

  /// It archived on [date], or open again (null).
  Project archivedOn(LocalDate? date) => _copy(id: id, archived: date);

  Project _copy({required int? id, required LocalDate? archived}) => Project(
    id: id,
    uuid: uuid,
    companyId: companyId,
    name: name,
    start: start,
    rate: rate,
    fixedPrice: fixedPrice,
    archived: archived,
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
      other.fixedPrice == fixedPrice &&
      other.archived == archived;

  @override
  int get hashCode =>
      Object.hash(id, uuid, companyId, name, start, rate, fixedPrice, archived);

  @override
  String toString() =>
      'Project($id, $name, from $start, '
      '${hourly ? '$rate an hour' : 'fixed $fixedPrice'}'
      '${archived == null ? '' : ', archived $archived'})';
}
