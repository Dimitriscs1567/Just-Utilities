import 'dart:math' as math;

import '../shared/finance_currency.dart';
import '../shared/fx_rates.dart';
import '../shared/local_date.dart';
import '../shared/year_month.dart';
import 'company.dart';
import 'hours_entry.dart';
import 'payment.dart';
import 'project.dart';

/// Less than this is nothing: prices and payments are in cents.
const _cent = 0.005;

/// A date and an amount (hours or money) that happened on it.
typedef DatedAmount = (LocalDate, double);

/// What filling [prices], in their order, with [paid] gives each: each takes
/// what's left of [paid], up to its price.
List<double> fillInOrder(List<double> prices, double paid) {
  var left = paid;
  final parts = <double>[];
  for (final price in prices) {
    final part = math.min(left, math.max(0.0, price));
    parts.add(part);
    left -= part;
  }
  return parts;
}

/// [projects] in the order their company's payments fill them: by start
/// date, and on the same date the one added first.
List<Project> inStartOrder(Iterable<Project> projects) =>
    [...projects]..sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      return byStart != 0 ? byStart : (a.id ?? 0).compareTo(b.id ?? 0);
    });

/// What [project] costs by the end of [asOf]: the hours logged by then ×
/// its rate, or its fixed price once it has started.
double priceOf(
  Project project,
  Iterable<HoursEntry> entries, {
  required LocalDate asOf,
}) {
  final rate = project.rate;
  if (rate == null) {
    return project.start.isAfter(asOf) ? 0 : project.fixedPrice!;
  }
  var hours = 0.0;
  for (final entry in entries) {
    if (!entry.date.isAfter(asOf)) hours += entry.hours;
  }
  return hours * rate;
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

  /// By date.
  final List<Payment> payments;

  List<HoursEntry> entriesOf(Project project) =>
      entries[project.id] ?? const [];

  /// What each project cost and was paid by the end of [date].
  CompanyStatus statusOn(LocalDate date) {
    final prices = [
      for (final project in projects)
        priceOf(project, entriesOf(project), asOf: date),
    ];
    var paid = 0.0;
    for (final payment in payments) {
      if (!payment.date.isAfter(date)) paid += payment.amount;
    }
    final parts = fillInOrder(prices, paid);
    return CompanyStatus(
      company: company,
      projects: [
        for (final (index, project) in projects.indexed)
          ProjectStatus(
            project: project,
            entries: entriesOf(project),
            hours: _hoursBy(entriesOf(project), date),
            price: prices[index],
            paid: parts[index],
          ),
      ],
      payments: payments,
      paid: paid,
    );
  }

  /// The days something changed what it's owed: hours, payments, a fixed
  /// price starting.
  List<LocalDate> get changeDays {
    final days = <LocalDate>{
      for (final project in projects) ...[
        if (!project.hourly) project.start,
        for (final entry in entriesOf(project)) entry.date,
      ],
      for (final payment in payments) payment.date,
    };
    return [...days]..sort();
  }
}

double _hoursBy(Iterable<HoursEntry> entries, LocalDate date) {
  var hours = 0.0;
  for (final entry in entries) {
    if (!entry.date.isAfter(date)) hours += entry.hours;
  }
  return hours;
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
        payments: [
          for (final payment in payments)
            if (payment.companyId == company.id) payment,
        ]..sort((a, b) => a.date.compareTo(b.date)),
      ),
  ];
}

/// A project's hours, price and part of its company's payments at one
/// moment, in its company's currency.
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

  /// Its part of the company's payments.
  final double paid;

  /// What's still owed for it.
  double get left => math.max(0, price - paid);

  /// Whether it costs something and that's all paid.
  bool get paidInFull => price > 0 && price - paid < _cent;

  /// The share of its price paid, 0 to 1 (0 while it costs nothing).
  double get paidFraction => price <= 0 ? 0 : (paid / price).clamp(0, 1);

  /// What [entry] costs: its hours × the rate; null on a fixed-price
  /// project, whose hours don't change its price.
  double? costOf(HoursEntry entry) => switch (project.rate) {
    final rate? => entry.hours * rate,
    null => null,
  };
}

/// A company's projects (in start order, each with its part of the
/// payments), its payments and what it owes, at one moment, in its
/// currency.
class CompanyStatus {
  const CompanyStatus({
    required this.company,
    required this.projects,
    required this.payments,
    required this.paid,
  });

  final Company company;

  /// In start order: the order payments fill them.
  final List<ProjectStatus> projects;

  /// By date.
  final List<Payment> payments;

  /// Its payments added up.
  final double paid;

  /// Its projects' prices added up.
  double get price => projects.fold(0, (sum, project) => sum + project.price);

  double get hours => projects.fold(0, (sum, project) => sum + project.hours);

  /// What it still owes.
  double get owed => math.max(0, price - paid);

  /// What it has paid beyond everything its projects cost so far; it
  /// covers the next hours.
  double get ahead => paid - price >= _cent ? paid - price : 0;

  /// The share of the price paid, 0 to 1.
  double get paidFraction =>
      price <= 0 ? (paid > 0 ? 1 : 0) : (paid / price).clamp(0, 1);

  ProjectStatus? project(int id) {
    for (final status in projects) {
      if (status.project.id == id) return status;
    }
    return null;
  }

  /// What a payment of [amount] would pay, in start order, if
  /// [replacing] (the payment being edited) were taken out first.
  PaymentEffect effectOf(double amount, {double replacing = 0}) {
    final before = paid - replacing;
    final prices = [for (final status in projects) status.price];
    final was = fillInOrder(prices, before);
    final now = fillInOrder(prices, before + amount);
    final parts = <PaymentPart>[];
    for (final (index, status) in projects.indexed) {
      final added = now[index] - was[index];
      if (added >= _cent) {
        parts.add(
          PaymentPart(
            project: status.project,
            amount: added,
            left: math.max(0, prices[index] - now[index]),
          ),
        );
      }
    }
    final price = prices.fold(0.0, (sum, price) => sum + price);
    final ahead =
        math.max(0.0, before + amount - price) - math.max(0.0, before - price);
    return PaymentEffect(parts: parts, ahead: ahead >= _cent ? ahead : 0);
  }
}

/// What a payment pays: its part of each project it reaches, and what's
/// paid ahead.
class PaymentEffect {
  const PaymentEffect({required this.parts, required this.ahead});

  final List<PaymentPart> parts;

  /// What it pays beyond everything owed so far.
  final double ahead;
}

/// A payment's part of one project, and what's still owed for the project
/// after it.
class PaymentPart {
  const PaymentPart({
    required this.project,
    required this.amount,
    required this.left,
  });

  final Project project;
  final double amount;
  final double left;
}

/// What a chart's scope covers, as dated amounts: one project, one company,
/// or every company in the totals' currency.
class ProjectsSeries {
  /// One company's work, its money × [factor] (into the totals' currency).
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

  /// One project of [work]: what it earned, and how its part of the
  /// company's payments grew (or shrank, when an older project's price
  /// grew and took money back).
  factory ProjectsSeries.ofProject(CompanyWork work, Project project) {
    final entries = work.entriesOf(project);
    final paid = <DatedAmount>[];
    var before = 0.0;
    for (final day in work.changeDays) {
      final now = work.statusOn(day).project(project.id!)?.paid ?? 0;
      if ((now - before).abs() >= _cent) paid.add((day, now - before));
      before = now;
    }
    final hours = [for (final entry in entries) (entry.date, entry.hours)];
    return ProjectsSeries(
      hours: hours,
      earned: _earnedOf(project, entries, 1),
      paid: paid,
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

  /// Payments on their days; for one project, the changes of its part of
  /// its company's payments.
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

/// The running total of [events] from [from] (null: from the first event)
/// to [today], as a line of steps: on each day it changes, the total of the
/// day before and of the day, and at the end today's. Events before [from]
/// make its starting total. Empty without events.
List<DatedAmount> runningTotal(
  List<DatedAmount> events, {
  required LocalDate? from,
  required LocalDate today,
}) {
  if (events.isEmpty) return const [];
  final byDay = <LocalDate, double>{};
  for (final (date, amount) in events) {
    byDay[date] = (byDay[date] ?? 0) + amount;
  }
  final days = [...byDay.keys]..sort();
  final start = from ?? days.first.addDays(-1);
  var total = 0.0;
  for (final day in days) {
    if (day.isBefore(start)) total += byDay[day]!;
  }
  final points = <DatedAmount>[(start, total)];
  for (final day in days) {
    if (day.isBefore(start) || day.isAfter(today)) continue;
    final dayBefore = day.addDays(-1);
    if (dayBefore.isAfter(points.last.$1)) points.add((dayBefore, total));
    total += byDay[day]!;
    if (day == points.last.$1) {
      points.last = (day, total);
    } else {
      points.add((day, total));
    }
  }
  if (today.isAfter(points.last.$1)) points.add((today, total));
  return points;
}

/// [events] added up by month, for every month from [first] to [last] (0
/// for a month without any).
List<(YearMonth, double)> monthlyTotals(
  List<DatedAmount> events,
  YearMonth first,
  YearMonth last,
) {
  final byMonth = <YearMonth, double>{};
  for (final (date, amount) in events) {
    final month = YearMonth.of(date);
    byMonth[month] = (byMonth[month] ?? 0) + amount;
  }
  return [
    for (var month = first; !month.isAfter(last); month = month.addMonths(1))
      (month, byMonth[month] ?? 0),
  ];
}

/// [events] from [from] on (null: all) added up.
double totalFrom(List<DatedAmount> events, LocalDate? from) {
  var total = 0.0;
  for (final (date, amount) in events) {
    if (from == null || !date.isBefore(from)) total += amount;
  }
  return total;
}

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

/// The overview's totals, in the totals' currency.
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

  /// What the companies still owe (one company's money paid ahead doesn't
  /// pay another's projects).
  final double owed;

  /// What companies have paid ahead.
  final double ahead;

  /// This month's hours, and what they're worth (with any fixed price
  /// starting this month).
  final double monthHours;
  final double monthEarned;
}

/// Projects' companies with their status today, and everything the
/// overview shows in the totals' [currency].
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

  /// The totals' currency.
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

  /// The project whose hours were logged last (the latest added), to log
  /// hours on next; among [companyId]'s projects when given. Null without
  /// projects.
  Project? lastLogged({int? companyId}) {
    Project? project;
    var latest = -1;
    for (final company in work) {
      if (companyId != null && company.company.id != companyId) continue;
      for (final candidate in company.projects) {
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
