import 'dart:math' as math;

import '../../utils/cents.dart';
import '../shared/dated_amounts.dart';
import '../shared/fill_in_order.dart';
import '../shared/finance_currency.dart';
import '../shared/fx_rates.dart';
import '../shared/local_date.dart';
import '../shared/year_month.dart';
import 'company.dart';
import 'hours_entry.dart';
import 'payment.dart';
import 'project.dart';

/// [projects] in the order payments go to them by themselves: by start
/// date, and on the same date the one added first.
List<Project> inStartOrder(Iterable<Project> projects) =>
    [...projects]..sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      return byStart != 0 ? byStart : (a.id ?? 0).compareTo(b.id ?? 0);
    });

/// [entries]' hours; with [asOf], only the ones by the end of that day.
double _hoursOf(Iterable<HoursEntry> entries, LocalDate? asOf) {
  var hours = 0.0;
  for (final entry in entries) {
    if (asOf == null || !entry.date.isAfter(asOf)) hours += entry.hours;
  }
  return hours;
}

/// What [project] costs, to the cent: the hours logged on it ([entries]) ×
/// its rate, or its fixed price once it has started. With [asOf], what it
/// cost by the end of that day.
double priceOf(
  Project project,
  Iterable<HoursEntry> entries, {
  LocalDate? asOf,
}) {
  final rate = project.rate;
  if (rate != null) return toCents(_hoursOf(entries, asOf) * rate);
  final started = asOf == null || !project.start.isAfter(asOf);
  return started ? toCents(project.fixedPrice!) : 0;
}

/// What [payments] give the project [id].
double _paidTo(int id, Iterable<Payment> payments) =>
    payments.fold(0, (sum, payment) => sum + payment.partOf(id));

/// How a payment of [amount] splits between a company's [open] projects
/// (in start order, each with what it owes): the ones [picked] (by id)
/// first, in that order, then the others, the oldest first, each up to what
/// it owes. What's beyond everything owed stays, paid ahead, on the last
/// one the payment reaches; when nothing is owed, on the first one picked,
/// else on the newest. Every project is in the answer, in the order the
/// payment pays them, with 0 when it doesn't reach it.
List<(Project, double)> _split(
  double amount,
  List<(Project, double)> open, {
  List<int> picked = const [],
}) {
  final chosen = [
    for (final id in picked) ...open.where((item) => item.$1.id == id),
  ];
  final order = [
    ...chosen,
    ...open.where((item) => !picked.contains(item.$1.id)),
  ];
  if (order.isEmpty) return const [];
  final owed = [for (final (_, owed) in order) owed];
  final parts = [for (final part in fillInOrder(owed, amount)) toCents(part)];
  final ahead = toCents(amount - parts.fold(0.0, (sum, part) => sum + part));
  if (ahead > 0) {
    final last = parts.lastIndexWhere((part) => part > 0);
    final index = last >= 0 ? last : (chosen.isEmpty ? parts.length - 1 : 0);
    parts[index] = toCents(parts[index] + ahead);
  }
  return [
    for (final (index, (project, _)) in order.indexed) (project, parts[index]),
  ];
}

/// [work]'s payments that have money without a project (its company had
/// none to connect it to), connected to its open projects as a new payment
/// would be ([_split]), the oldest payment first. Empty when there's
/// nothing to connect or nothing to connect it to.
List<Payment> connectWaiting(CompanyWork work) {
  final owed = {
    for (final project in work.projects)
      if (!project.isArchived)
        project:
            priceOf(project, work.entriesOf(project)) -
            _paidTo(project.id!, work.payments),
  };
  if (owed.isEmpty) return const [];
  final connected = <Payment>[];
  for (final payment in work.payments) {
    final waiting = payment.waiting;
    if (waiting == 0) continue;
    final parts = _split(waiting, [
      for (final MapEntry(key: project, value: owed) in owed.entries)
        (project, toCents(owed)),
    ]);
    for (final (project, amount) in parts) {
      owed[project] = owed[project]! - amount;
    }
    connected.add(
      payment.connectedTo([
        for (final (project, amount) in parts)
          if (amount > 0)
            PaymentProject(projectId: project.id!, amount: amount),
      ]),
    );
  }
  return connected;
}

/// A company with everything it has: its projects in start order, their
/// hours, and its payments.
class CompanyWork {
  CompanyWork({
    required this.company,
    required Iterable<Project> projects,
    required this.entries,
    required this.payments,
  }) : projects = inStartOrder(projects);

  final Company company;

  /// In start order.
  final List<Project> projects;

  /// Each project's hours (by project id), by date.
  final Map<int, List<HoursEntry>> entries;

  /// By date, the ones of a day in the order they were added.
  final List<Payment> payments;

  List<HoursEntry> entriesOf(Project project) =>
      entries[project.id] ?? const [];

  /// What each project cost and was paid by the end of [date].
  CompanyStatus statusOn(LocalDate date) {
    final made = [
      for (final payment in payments)
        if (!payment.date.isAfter(date)) payment,
    ];
    return CompanyStatus(
      company: company,
      projects: [
        for (final project in projects)
          ProjectStatus(
            project: project,
            entries: entriesOf(project),
            hours: _hoursOf(entriesOf(project), date),
            price: priceOf(project, entriesOf(project), asOf: date),
            paid: _paidTo(project.id!, made),
          ),
      ],
      payments: payments,
      paid: made.fold(0, (sum, payment) => sum + payment.amount),
    );
  }
}

/// [companies] with their projects, hours and payments, in the companies'
/// order.
List<CompanyWork> companiesWork({
  required List<Company> companies,
  required List<Project> projects,
  required List<HoursEntry> entries,
  required List<Payment> payments,
}) {
  final byProject = <int, List<HoursEntry>>{};
  for (final entry in entries) {
    byProject.putIfAbsent(entry.projectId, () => []).add(entry);
  }
  for (final list in byProject.values) {
    list.sort((a, b) => a.date.compareTo(b.date));
  }
  return [
    for (final company in companies)
      CompanyWork(
        company: company,
        projects: [
          for (final project in projects)
            if (project.companyId == company.id) project,
        ],
        entries: byProject,
        payments:
            [
              for (final payment in payments)
                if (payment.companyId == company.id) payment,
            ]..sort((a, b) {
              final byDate = a.date.compareTo(b.date);
              return byDate != 0 ? byDate : (a.id ?? 0).compareTo(b.id ?? 0);
            }),
      ),
  ];
}

/// A project's hours, its price and what was paid of it at one moment, in
/// its company's currency.
class ProjectStatus {
  const ProjectStatus({
    required this.project,
    required this.entries,
    required this.hours,
    required this.price,
    required this.paid,
  });

  final Project project;

  /// Every line of its hours, by date.
  final List<HoursEntry> entries;
  final double hours;

  /// What it costs so far: its hours × its rate, or its fixed price.
  final double price;

  /// Its parts of the company's payments.
  final double paid;

  /// What's still owed for it.
  double get left => math.max(0, toCents(price - paid));

  /// What it was paid beyond its price: it covers its next hours.
  double get ahead => math.max(0, toCents(paid - price));

  /// Whether it costs something and that's all paid.
  bool get paidInFull => price > 0 && left == 0;

  /// Whether it can be archived: only an open one that's paid in full.
  bool get canArchive => !project.isArchived && paidInFull;

  /// The share of its price paid, 0 to 1; while it costs nothing, 1 once
  /// it's paid ahead.
  double get paidFraction =>
      price <= 0 ? (ahead > 0 ? 1 : 0) : (paid / price).clamp(0, 1);

  /// What [entry] costs: its hours × the rate; null on a fixed-price
  /// project, whose hours don't change its price.
  double? costOf(HoursEntry entry) => switch (project.rate) {
    final rate? => entry.hours * rate,
    null => null,
  };
}

/// A company's projects (in start order, each with what was paid of it),
/// its payments and what it owes, at one moment, in its currency.
class CompanyStatus {
  const CompanyStatus({
    required this.company,
    required this.projects,
    required this.payments,
    required this.paid,
  });

  final Company company;

  /// Open and archived, in start order: the order payments go to them by
  /// themselves.
  final List<ProjectStatus> projects;

  /// By date.
  final List<Payment> payments;

  /// Its payments added up.
  final double paid;

  /// The projects that aren't archived, in start order.
  List<ProjectStatus> get open => [
    for (final status in projects)
      if (!status.project.isArchived) status,
  ];

  /// The archived projects, the last archived first (in start order when
  /// archived on the same day).
  List<ProjectStatus> get archived {
    final list =
        [
          for (final (index, status) in projects.indexed)
            if (status.project.archived case final date?) (date, index, status),
        ]..sort((a, b) {
          final byDate = b.$1.compareTo(a.$1);
          return byDate != 0 ? byDate : a.$2.compareTo(b.$2);
        });
    return [for (final (_, _, status) in list) status];
  }

  /// Its projects' prices added up.
  double get price => projects.fold(0, (sum, project) => sum + project.price);

  double get hours => projects.fold(0, (sum, project) => sum + project.hours);

  /// What it still owes: one project's money paid ahead doesn't pay
  /// another.
  double get owed =>
      toCents(projects.fold(0, (sum, project) => sum + project.left));

  /// How much of [price] is paid.
  double get paidOfPrice => toCents(price - owed);

  /// What it has paid beyond its projects' prices: ahead on a project, for
  /// its next hours, or before there was one.
  double get ahead => math.max(0, toCents(paid - paidOfPrice));

  /// The share of the price paid, 0 to 1.
  double get paidFraction =>
      price <= 0 ? (paid > 0 ? 1 : 0) : (paidOfPrice / price).clamp(0, 1);

  ProjectStatus? project(int id) {
    for (final status in projects) {
      if (status.project.id == id) return status;
    }
    return null;
  }

  /// The payments that belong to the project [id], by date.
  List<Payment> paymentsOf(int id) => [
    for (final payment in payments)
      if (payment.partOf(id) > 0) payment,
  ];

  /// The archived projects [payment] belongs to: while there's one, the
  /// payment can't be changed.
  List<Project> archivedOf(Payment payment) => [
    for (final part in payment.projects)
      if (project(part.projectId)?.project case final project?
          when project.isArchived)
        project,
  ];
}

/// A payment being added to a company or edited: the open projects it can
/// go to, and how it splits between them.
class PaymentPlan {
  PaymentPlan(this.status, {required this.uuid});

  /// The company today, with every payment it made.
  final CompanyStatus status;

  /// The payment's; one of [status]'s payments has it when it's edited.
  final String uuid;

  /// The payment as it's saved; null for a new one.
  late final Payment? _saved = status.payments
      .where((payment) => payment.uuid == uuid)
      .firstOrNull;

  /// The company's other payments.
  late final List<Payment> _others = [
    for (final payment in status.payments)
      if (payment.uuid != uuid) payment,
  ];

  /// The open projects, in start order, each with its price less what the
  /// other payments pay of it: below 0 when they pay it ahead.
  late final List<(ProjectStatus, double)> _open = [
    for (final status in status.open)
      (status, toCents(status.price - _paidTo(status.project.id!, _others))),
  ];

  /// Whether no open project owes anything, so the payment is paid ahead.
  late final bool nothingOwed = _open.every((item) => item.$2 <= 0);

  /// The projects it can go to, in start order, each with what it owes
  /// without this payment: the open ones that owe something, and the ones
  /// it belongs to as saved; every open one when nothing is owed.
  late final List<(ProjectStatus, double)> choices = [
    for (final (status, owed) in _open)
      if (owed > 0 ||
          nothingOwed ||
          (_saved?.partOf(status.project.id!) ?? 0) > 0)
        (status, math.max(0, owed)),
  ];

  /// How [amount] splits when the user picked [picked] (by id), in the
  /// order it pays them: the ones picked first, up to what each owes, then,
  /// by itself, the oldest that still owe. What's beyond everything owed
  /// stays on the last one it reaches, paid ahead. The ones picked are all
  /// there, with 0 when the payment doesn't reach them.
  List<PaymentPart> split(double amount, List<int> picked) => [
    for (final (project, part) in _split(amount, [
      for (final (status, owed) in _open) (status.project, owed),
    ], picked: picked))
      if (part > 0 || picked.contains(project.id))
        _part(project, part, picked: picked.contains(project.id)),
  ];

  /// The split of the payment as it's saved, every project of it picked;
  /// empty for a new one.
  late final List<PaymentPart> saved = [
    for (final part in _saved?.projects ?? const <PaymentProject>[])
      if (status.project(part.projectId)?.project case final project?)
        _part(project, part.amount, picked: true),
  ];

  PaymentPart _part(Project project, double amount, {required bool picked}) {
    final owed = _open
        .where((item) => item.$1.project.id == project.id)
        .map((item) => item.$2)
        .firstOrNull;
    final rest = toCents((owed ?? 0) - amount);
    return PaymentPart(
      project: project,
      amount: amount,
      left: math.max(0, rest),
      ahead: math.max(0, -rest),
      picked: picked,
    );
  }
}

/// A payment's part of one project, and how the project stands with every
/// payment counted.
class PaymentPart {
  const PaymentPart({
    required this.project,
    required this.amount,
    required this.left,
    required this.ahead,
    required this.picked,
  });

  final Project project;
  final double amount;

  /// What's still owed for the project.
  final double left;

  /// What the project is paid ahead.
  final double ahead;

  /// Whether the user picked the project; else the payment goes to it by
  /// itself.
  final bool picked;
}

/// What a chart's scope covers, as dated amounts: one project, one company,
/// or every company in the picked currency.
class ProjectsSeries {
  /// One company's work, its money × [factor] (into the picked currency).
  factory ProjectsSeries.ofCompany(CompanyWork work, {double factor = 1}) {
    final hours = <DatedAmount>[];
    final earned = <DatedAmount>[];
    final projectHours = <(Project, List<DatedAmount>)>[];
    for (final project in work.projects) {
      final own = [
        for (final entry in work.entriesOf(project)) (entry.date, entry.hours),
      ];
      hours.addAll(own);
      projectHours.add((project, own));
      earned.addAll(_earnedOf(project, work.entriesOf(project), factor));
    }
    return ProjectsSeries(
      hours: hours,
      earned: earned,
      paid: [
        for (final payment in work.payments)
          (payment.date, payment.amount * factor),
      ],
      projectHours: projectHours,
    );
  }

  /// One project of [work]: what it earned, and its parts of the company's
  /// payments, × [factor] (into the picked currency).
  factory ProjectsSeries.ofProject(
    CompanyWork work,
    Project project, {
    double factor = 1,
  }) {
    final entries = work.entriesOf(project);
    final hours = [for (final entry in entries) (entry.date, entry.hours)];
    return ProjectsSeries(
      hours: hours,
      earned: _earnedOf(project, entries, factor),
      paid: [
        for (final payment in work.payments)
          if (payment.partOf(project.id!) case final part when part > 0)
            (payment.date, part * factor),
      ],
      projectHours: [(project, hours)],
    );
  }

  /// [parts] together (every company's, already in one currency).
  factory ProjectsSeries.merge(Iterable<ProjectsSeries> parts) =>
      ProjectsSeries(
        hours: [for (final part in parts) ...part.hours],
        earned: [for (final part in parts) ...part.earned],
        paid: [for (final part in parts) ...part.paid],
        projectHours: [for (final part in parts) ...part.projectHours],
      );

  const ProjectsSeries({
    required this.hours,
    required this.earned,
    required this.paid,
    required this.projectHours,
  });

  /// Hours logged, on their days.
  final List<DatedAmount> hours;

  /// What the work is worth: each hourly line's cost on its day, and each
  /// fixed price on its project's start date.
  final List<DatedAmount> earned;

  /// Payments on their days; for one project, its parts of them.
  final List<DatedAmount> paid;

  /// Each project's hours, on their days, for hours by project.
  final List<(Project, List<DatedAmount>)> projectHours;

  bool get isEmpty => hours.isEmpty && earned.isEmpty && paid.isEmpty;

  /// The first day anything happened; null when nothing did.
  LocalDate? get first {
    LocalDate? first;
    for (final (date, _) in [...hours, ...earned, ...paid]) {
      if (first == null || date.isBefore(first)) first = date;
    }
    return first;
  }
}

List<DatedAmount> _earnedOf(
  Project project,
  List<HoursEntry> entries,
  double factor,
) => switch (project.rate) {
  final rate? => [
    for (final entry in entries) (entry.date, entry.hours * rate * factor),
  ],
  null => [(project.start, project.fixedPrice! * factor)],
};

/// A calendar year's hours, earnings and payments.
class ProjectsYear {
  const ProjectsYear({
    required this.year,
    required this.hours,
    required this.earned,
    required this.paid,
  });

  final int year;
  final double hours;
  final double earned;
  final double paid;
}

/// Every year in which anything happened, newest first.
List<ProjectsYear> yearlyTotals(ProjectsSeries series) {
  final years = <int, List<double>>{};
  void add(List<DatedAmount> events, int index) {
    for (final (date, amount) in events) {
      years.putIfAbsent(date.year, () => [0, 0, 0])[index] += amount;
    }
  }

  add(series.hours, 0);
  add(series.earned, 1);
  add(series.paid, 2);
  final sorted = [...years.keys]..sort((a, b) => b - a);
  return [
    for (final year in sorted)
      ProjectsYear(
        year: year,
        hours: years[year]![0],
        earned: years[year]![1],
        paid: years[year]![2],
      ),
  ];
}

/// Each project's hours from [from] on (null: all), the most first;
/// projects without any are left out.
List<(Project, double)> hoursByProject(ProjectsSeries series, LocalDate? from) {
  final shares = [
    for (final (project, hours) in series.projectHours)
      if (totalFrom(hours, from) case final total when total > 0)
        (project, total),
  ];
  return shares..sort((a, b) => b.$2.compareTo(a.$2));
}

/// The overview's totals, in the picked currency.
class ProjectsTotals {
  const ProjectsTotals({
    required this.earned,
    required this.paid,
    required this.owed,
    required this.ahead,
    required this.monthHours,
    required this.monthEarned,
  });

  /// What every project costs so far.
  final double earned;

  /// Every payment.
  final double paid;

  /// What the companies still owe (money paid ahead doesn't pay another
  /// project).
  final double owed;

  /// What companies have paid ahead.
  final double ahead;

  /// This month's hours, and what they're worth (with any fixed price
  /// starting this month).
  final double monthHours;
  final double monthEarned;
}

/// Projects' companies with their status today, and everything the
/// overview shows in the picked [currency].
class ProjectsFigures {
  ProjectsFigures({
    required this.currency,
    required this.today,
    required this.work,
    required FxRates? rates,
  }) : statuses = [for (final company in work) company.statusOn(today)],
       factors = {
         for (final company in work)
           company.company.id!: convertMoney(
             1,
             company.company.currency.code,
             currency.code,
             rates,
           ),
       };

  /// The currency picked on the chip.
  final FinanceCurrency currency;
  final LocalDate today;

  /// Every company, in the order they were added.
  final List<CompanyWork> work;

  /// Every company's status today, in [work]'s order.
  final List<CompanyStatus> statuses;

  /// What a company's money is multiplied by to be in [currency]; null
  /// while its rate is missing.
  final Map<int, double?> factors;

  /// Whether some company can't be converted into [currency] yet.
  bool get missingRates => factors.values.contains(null);

  CompanyWork? workOf(int companyId) {
    for (final company in work) {
      if (company.company.id == companyId) return company;
    }
    return null;
  }

  CompanyStatus? companyStatus(int companyId) {
    for (final status in statuses) {
      if (status.company.id == companyId) return status;
    }
    return null;
  }

  /// The project [projectId], with its company's status; null when it
  /// isn't here.
  (CompanyStatus, ProjectStatus)? projectStatus(int projectId) {
    for (final company in statuses) {
      if (company.project(projectId) case final project?) {
        return (company, project);
      }
    }
    return null;
  }

  /// The overview's totals; null while a rate is missing.
  late final ProjectsTotals? totals = _totals();

  ProjectsTotals? _totals() {
    if (missingRates) return null;
    var earned = 0.0;
    var paid = 0.0;
    var owed = 0.0;
    var ahead = 0.0;
    final month = YearMonth.of(today);
    var monthHours = 0.0;
    var monthEarned = 0.0;
    for (final (index, status) in statuses.indexed) {
      final factor = factors[status.company.id]!;
      earned += status.price * factor;
      paid += status.paid * factor;
      owed += status.owed * factor;
      ahead += status.ahead * factor;
      final series = ProjectsSeries.ofCompany(work[index], factor: factor);
      for (final (date, hours) in series.hours) {
        if (YearMonth.of(date) == month) monthHours += hours;
      }
      for (final (date, amount) in series.earned) {
        if (YearMonth.of(date) == month) monthEarned += amount;
      }
    }
    return ProjectsTotals(
      earned: earned,
      paid: paid,
      owed: owed,
      ahead: ahead,
      monthHours: monthHours,
      monthEarned: monthEarned,
    );
  }

  /// What the overview's charts draw, in [currency]; null while a rate is
  /// missing.
  late final ProjectsSeries? overviewSeries = missingRates
      ? null
      : ProjectsSeries.merge([
          for (final company in work)
            ProjectsSeries.ofCompany(
              company,
              factor: factors[company.company.id]!,
            ),
        ]);

  /// The open project whose hours were logged last (the latest added), to
  /// log hours on next; among [companyId]'s projects when given. Null
  /// without an open project.
  Project? lastLogged({int? companyId}) {
    Project? project;
    var latest = -1;
    for (final company in work) {
      if (companyId != null && company.company.id != companyId) continue;
      for (final candidate in company.projects) {
        if (candidate.isArchived) continue;
        project ??= candidate;
        for (final entry in company.entriesOf(candidate)) {
          if ((entry.id ?? 0) > latest) {
            latest = entry.id ?? 0;
            project = candidate;
          }
        }
      }
    }
    return project;
  }
}
