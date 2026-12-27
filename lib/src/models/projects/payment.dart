import '../../utils/cents.dart';
import '../../utils/ids.dart';
import '../shared/local_date.dart';

/// Money a company paid the user, in the company's currency. It belongs to
/// one or more of the company's [projects], each with its part of it, and
/// stays with them as saved: hours logged later don't move it.
class Payment {
  const Payment({
    this.id,
    required this.uuid,
    required this.companyId,
    required this.date,
    required this.amount,
    this.projects = const [],
  });

  /// The payment the database's `payments` store keeps under [id].
  factory Payment.fromJson(int id, Map<String, Object?> json) => Payment(
    id: id,
    uuid: json['uuid']! as String,
    companyId: json['companyId']! as int,
    date: LocalDate.parse(json['date']! as String),
    amount: (json['amount']! as num).toDouble(),
    projects: PaymentProject.listFromJson(json['projects']! as List<Object?>),
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int companyId;
  final LocalDate date;

  /// Above 0.
  final double amount;

  /// The projects it belongs to (each once), in the order it pays them,
  /// with what each gets of it: [amount] in all, but for what's [waiting].
  final List<PaymentProject> projects;

  /// What the project [id] gets of it; 0 when it doesn't belong to it.
  double partOf(int id) {
    for (final project in projects) {
      if (project.projectId == id) return project.amount;
    }
    return 0;
  }

  /// What has no project yet: its company had none to connect it to, so it
  /// waits for the next one. (Parts are to the cent; less than one is only
  /// rounding.)
  double get waiting {
    final rest =
        amount - projects.fold(0.0, (sum, project) => sum + project.amount);
    return rest < 0.0075 ? 0 : toCents(rest);
  }

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'companyId': companyId,
    'date': date.toString(),
    'amount': amount,
    'projects': PaymentProject.listToJson(projects),
  };

  Payment copyWith({
    int? id,
    int? companyId,
    double? amount,
    List<PaymentProject>? projects,
  }) => Payment(
    id: id ?? this.id,
    uuid: uuid,
    companyId: companyId ?? this.companyId,
    date: date,
    amount: amount ?? this.amount,
    projects: projects ?? this.projects,
  );

  /// It with [parts] of it connected to projects too, on top of what they
  /// get of it already.
  Payment connectedTo(List<PaymentProject> parts) {
    final amounts = {
      for (final project in projects) project.projectId: project.amount,
    };
    for (final PaymentProject(projectId: id, :amount) in parts) {
      amounts[id] = toCents((amounts[id] ?? 0) + amount);
    }
    return copyWith(
      projects: [
        for (final MapEntry(key: id, value: amount) in amounts.entries)
          PaymentProject(projectId: id, amount: amount),
      ],
    );
  }

  /// It without the part of the project [id], which is taken out of its
  /// [amount]; null when nothing is left of it.
  Payment? without(int id) {
    final others = [
      for (final project in projects)
        if (project.projectId != id) project,
    ];
    if (others.isEmpty && waiting == 0) return null;
    return copyWith(amount: toCents(amount - partOf(id)), projects: others);
  }

  /// It when the project [id] moves to the company [companyId] and takes
  /// its part along: what stays with its own company (null when it's all
  /// the project's) and what goes with the project, a payment of its own
  /// unless nothing stays.
  ({Payment? stays, Payment goes}) movedWith(int id, {required int companyId}) {
    final stays = without(id);
    return (
      stays: stays,
      goes: stays == null
          ? copyWith(companyId: companyId)
          : Payment(
              uuid: newUuid(),
              companyId: companyId,
              date: date,
              amount: partOf(id),
              projects: [PaymentProject(projectId: id, amount: partOf(id))],
            ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Payment &&
      other.id == id &&
      other.uuid == uuid &&
      other.companyId == companyId &&
      other.date == date &&
      other.amount == amount &&
      PaymentProject.sameList(other.projects, projects);

  @override
  int get hashCode =>
      Object.hash(id, uuid, companyId, date, amount, Object.hashAll(projects));

  @override
  String toString() =>
      'Payment($id, $date, $amount${projects.isEmpty ? '' : ', $projects'})';
}

/// A project a [Payment] belongs to, and how much of it that project gets.
class PaymentProject {
  const PaymentProject({required this.projectId, required this.amount});

  factory PaymentProject.fromJson(Map<String, Object?> json) => PaymentProject(
    projectId: json['projectId']! as int,
    amount: (json['amount']! as num).toDouble(),
  );

  /// The list a payment's record keeps under `projects`.
  static List<PaymentProject> listFromJson(List<Object?> json) => [
    for (final item in json)
      PaymentProject.fromJson(item! as Map<String, Object?>),
  ];

  static List<Object?> listToJson(List<PaymentProject> projects) => [
    for (final project in projects) project.toJson(),
  ];

  /// Whether [a] and [b] are the same projects in the same order, each with
  /// the same amount.
  static bool sameList(List<PaymentProject> a, List<PaymentProject> b) {
    if (a.length != b.length) return false;
    for (final (index, project) in a.indexed) {
      if (project != b[index]) return false;
    }
    return true;
  }

  /// One of the payment's company's projects.
  final int projectId;

  /// Its part of the payment, to the cent; above 0.
  final double amount;

  Map<String, Object?> toJson() => {'projectId': projectId, 'amount': amount};

  @override
  bool operator ==(Object other) =>
      other is PaymentProject &&
      other.projectId == projectId &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(projectId, amount);

  @override
  String toString() => 'PaymentProject($projectId: $amount)';
}
