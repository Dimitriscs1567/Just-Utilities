import '../shared/local_date.dart';

/// Money a company paid the user, in the company's currency. It can be for
/// some of the company's [projects], each with its part of it; money
/// without a project fills the company's projects in the order they
/// started.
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

  /// The projects it's for (each once), in the order the user picked them,
  /// with what each gets of it: [amount] in all at most. Saved with the
  /// payment, so hours logged later don't change it.
  final List<PaymentProject> projects;

  /// What its [projects] get in all.
  double get assigned =>
      projects.fold(0, (sum, project) => sum + project.amount);

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'companyId': companyId,
    'date': date.toString(),
    'amount': amount,
    'projects': PaymentProject.listToJson(projects),
  };

  Payment copyWith({int? id, double? amount, List<PaymentProject>? projects}) =>
      Payment(
        id: id ?? this.id,
        uuid: uuid,
        companyId: companyId,
        date: date,
        amount: amount ?? this.amount,
        projects: projects ?? this.projects,
      );

  /// It without the projects [remove] picks (by id): their parts of it have
  /// no project then.
  Payment withoutProjects(bool Function(int projectId) remove) => copyWith(
    projects: [
      for (final project in projects)
        if (!remove(project.projectId)) project,
    ],
  );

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

/// A project a [Payment] is for, and how much of it that project gets.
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
