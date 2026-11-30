import '../shared/local_date.dart';

/// Hours worked on a project on one day, and what was worked on ([task]).
class HoursEntry {
  const HoursEntry({
    this.id,
    required this.uuid,
    required this.projectId,
    required this.date,
    required this.hours,
    required this.task,
  });

  /// The entry the database's `hours` store keeps under [id].
  factory HoursEntry.fromJson(int id, Map<String, Object?> json) => HoursEntry(
    id: id,
    uuid: json['uuid']! as String,
    projectId: json['projectId']! as int,
    date: LocalDate.parse(json['date']! as String),
    hours: (json['hours']! as num).toDouble(),
    task: json['task']! as String,
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int projectId;
  final LocalDate date;

  /// Above 0; halves and quarters are common (1.5).
  final double hours;

  /// What was worked on: "Deploy website".
  final String task;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'projectId': projectId,
    'date': date.toString(),
    'hours': hours,
    'task': task,
  };

  HoursEntry copyWith({int? id}) => HoursEntry(
    id: id ?? this.id,
    uuid: uuid,
    projectId: projectId,
    date: date,
    hours: hours,
    task: task,
  );

  @override
  bool operator ==(Object other) =>
      other is HoursEntry &&
      other.id == id &&
      other.uuid == uuid &&
      other.projectId == projectId &&
      other.date == date &&
      other.hours == hours &&
      other.task == task;

  @override
  int get hashCode => Object.hash(id, uuid, projectId, date, hours, task);

  @override
  String toString() => 'HoursEntry($id, $date, $hours h, $task)';
}
