import 'package:just_utilities/src/models/projects/company.dart';
import 'package:just_utilities/src/models/projects/hours_entry.dart';
import 'package:just_utilities/src/models/projects/payment.dart';
import 'package:just_utilities/src/models/projects/project.dart';
import 'package:just_utilities/src/models/projects/projects_chart.dart';
import 'package:just_utilities/src/models/projects/projects_settings.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/repositories/projects/projects_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/utils/ids.dart';

// Made-up companies and figures; the user's own stay out of the repository.

Company company(
  String name, {
  FinanceCurrency currency = FinanceCurrency.eur,
}) => Company(uuid: newUuid(), name: name, currency: currency);

Project hourly(int companyId, String name, String start, double rate) =>
    Project(
      uuid: newUuid(),
      companyId: companyId,
      name: name,
      start: LocalDate.parse(start),
      rate: rate,
    );

Project fixed(int companyId, String name, String start, double price) =>
    Project(
      uuid: newUuid(),
      companyId: companyId,
      name: name,
      start: LocalDate.parse(start),
      fixedPrice: price,
    );

HoursEntry hours(int projectId, String date, double hours, String task) =>
    HoursEntry(
      uuid: newUuid(),
      projectId: projectId,
      date: LocalDate.parse(date),
      hours: hours,
      task: task,
    );

/// A payment, with [parts] (project id: amount) of it for projects; without
/// them it waits for its company's first project.
Payment payment(
  int companyId,
  String date,
  double amount, {
  Map<int, double> parts = const {},
}) => Payment(
  uuid: newUuid(),
  companyId: companyId,
  date: LocalDate.parse(date),
  amount: amount,
  projects: [
    for (final MapEntry(key: id, value: amount) in parts.entries)
      PaymentProject(projectId: id, amount: amount),
  ],
);

/// Stores, in a new database (so the ids below are theirs):
///
/// - Acme (EUR, company 1): Website (project 1), a fixed price of €4,000
///   from 10 Jan 2026; App (2), €60/h from 1 Feb 2026, 14.5 h (€870) in
///   four lines; Support (3), €40/h from 1 Jun 2026, 3.5 h (€140) in two
///   lines, one of them on 20 Nov 2026; payments of €3,000 (1 Mar 2026,
///   payment 1, all Website's) and €1,500 (15 Aug 2026, payment 2: €1,000
///   Website's, €500 App's). So Website is paid in full, App has €370 left
///   and Support €140: €510 owed.
/// - with [nordic], Nordic AB (SEK, company 2): Shop (4), 500 kr/h from 1
///   Sep 2026, 6 h (3,000 kr), 2 h of them on 25 Nov 2026; a payment of
///   1,000 kr (1 Oct 2026, payment 3): 2,000 kr owed.
///
/// Then [charts] on their screens, the totals' currency when given, and
/// the projects of [archived] (id: date) archived.
Future<void> Function(AppDatabase db) seedProjects({
  bool nordic = true,
  Map<ProjectsScope, List<ProjectsChartKind>> charts = const {},
  FinanceCurrency? currency = FinanceCurrency.eur,
  Map<int, String> archived = const {},
}) => (db) async {
  final repository = ProjectsRepository(db);
  final acme = (await repository.saveCompany(company('Acme'))).id!;
  final website = (await repository.saveProject(
    fixed(acme, 'Website', '2026-01-10', 4000),
  )).id!;
  final app = (await repository.saveProject(
    hourly(acme, 'App', '2026-02-01', 60),
  )).id!;
  final support = (await repository.saveProject(
    hourly(acme, 'Support', '2026-06-01', 40),
  )).id!;
  for (final entry in [
    hours(app, '2026-02-03', 5, 'Sign-in screen'),
    hours(app, '2026-02-10', 3, 'Profile page'),
    hours(app, '2026-03-05', 4, 'Payments'),
    hours(app, '2026-07-20', 2.5, 'Fixes'),
    hours(support, '2026-06-02', 2, 'Server update'),
    hours(support, '2026-11-20', 1.5, 'Backups'),
  ]) {
    await repository.saveHours(entry);
  }
  await repository.savePayment(
    payment(acme, '2026-03-01', 3000, parts: {website: 3000}),
  );
  await repository.savePayment(
    payment(acme, '2026-08-15', 1500, parts: {website: 1000, app: 500}),
  );
  if (nordic) {
    final id = (await repository.saveCompany(
      company('Nordic AB', currency: FinanceCurrency.sek),
    )).id!;
    final shop = (await repository.saveProject(
      hourly(id, 'Shop', '2026-09-01', 500),
    )).id!;
    await repository.saveHours(hours(shop, '2026-09-02', 4, 'Product pages'));
    await repository.saveHours(hours(shop, '2026-11-25', 2, 'Checkout'));
    await repository.savePayment(
      payment(id, '2026-10-01', 1000, parts: {shop: 1000}),
    );
  }
  for (final MapEntry(key: scope, value: kinds) in charts.entries) {
    await repository.saveCharts(scope, [
      for (final kind in kinds) newProjectsChart(kind),
    ]);
  }
  if (currency != null) {
    await repository.saveSettings(ProjectsSettings(currency: currency));
  }
  for (final MapEntry(key: id, value: date) in archived.entries) {
    await repository.archiveProject(id, LocalDate.parse(date));
  }
};
