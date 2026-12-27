import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/projects/company.dart';
import '../../models/projects/company_money.dart';
import '../../models/projects/hours_entry.dart';
import '../../models/projects/payment.dart';
import '../../models/projects/project.dart';
import '../../models/projects/projects_chart.dart';
import '../../models/projects/projects_math.dart';
import '../../models/projects/projects_settings.dart';
import '../../models/shared/finance_currency.dart';
import '../../models/shared/fx_rates.dart';
import '../../repositories/projects/projects_repository.dart';
import '../shared/database_provider.dart';
import '../shared/exchange_rates_providers.dart';
import '../shared/formats_providers.dart';
import '../shared/today_providers.dart';

final projectsRepositoryProvider = Provider<ProjectsRepository>(
  (ref) => ProjectsRepository(ref.watch(databaseProvider)),
);

/// Every company, in the order they were added.
final companiesProvider = StreamProvider<List<Company>>(
  (ref) => ref.watch(projectsRepositoryProvider).watchCompanies(),
);

/// Every project, in the order they were added.
final projectsProvider = StreamProvider<List<Project>>(
  (ref) => ref.watch(projectsRepositoryProvider).watchProjects(),
);

/// Every line of hours, by date.
final hoursEntriesProvider = StreamProvider<List<HoursEntry>>(
  (ref) => ref.watch(projectsRepositoryProvider).watchHours(),
);

/// Every payment, by date.
final paymentsProvider = StreamProvider<List<Payment>>(
  (ref) => ref.watch(projectsRepositoryProvider).watchPayments(),
);

/// A screen's charts, in order.
final projectsChartsProvider =
    StreamProvider.family<List<ProjectsChart>, ProjectsScope>(
      (ref, scope) => ref.watch(projectsRepositoryProvider).watchCharts(scope),
    );

/// Every screen's charts.
final allProjectsChartsProvider =
    StreamProvider<Map<ProjectsScope, List<ProjectsChart>>>(
      (ref) => ref.watch(projectsRepositoryProvider).watchAllCharts(),
    );

/// The currency the user picked on the chip; null until they pick one.
final projectsSettingsProvider = StreamProvider<ProjectsSettings?>(
  (ref) => ref.watch(projectsRepositoryProvider).watchSettings(),
);

/// The currency Projects' pages show every amount in: the one picked on
/// the chip, until then the currency of the company with the latest hours
/// (else the first company's), else EUR.
final projectsCurrencyProvider = Provider<FinanceCurrency>((ref) {
  final picked = ref.watch(projectsSettingsProvider).value?.currency;
  if (picked != null) return picked;
  final companies = ref.watch(companiesProvider).value ?? const [];
  final projects = ref.watch(projectsProvider).value ?? const [];
  final entries = ref.watch(hoursEntriesProvider).value ?? const [];
  HoursEntry? latest;
  for (final entry in entries) {
    if (latest == null || (entry.id ?? 0) > (latest.id ?? 0)) latest = entry;
  }
  final projectId = latest?.projectId;
  final companyId = projects
      .where((project) => project.id == projectId)
      .firstOrNull
      ?.companyId;
  return companies
          .where((company) => company.id == companyId)
          .firstOrNull
          ?.currency ??
      companies.firstOrNull?.currency ??
      FinanceCurrency.eur;
});

/// Whether some company isn't in the picked currency, so Projects needs
/// today's ECB rate.
final projectsNeedRatesProvider = Provider<bool>((ref) {
  final currency = ref.watch(projectsCurrencyProvider);
  final companies = ref.watch(companiesProvider).value ?? const [];
  return companies.any((company) => company.currency != currency);
});

/// How the pages show the money of a company whose currency is the one
/// given: in the picked one.
final companyMoneyProvider = Provider.family<CompanyMoney, FinanceCurrency>((
  ref,
  own,
) {
  final picked = ref.watch(projectsCurrencyProvider);
  final rates = ref.watch(fxRatesProvider).value;
  return CompanyMoney(
    ref.watch(formatsProvider),
    own: own,
    picked: picked,
    factor: convertMoney(1, own.code, picked.code, rates),
  );
});

/// Projects' companies with their projects, hours and payments, their
/// status today, and the overview's figures in the picked currency; null
/// while they load.
final projectsFiguresProvider = Provider<ProjectsFigures?>((ref) {
  final companies = ref.watch(companiesProvider).value;
  final projects = ref.watch(projectsProvider).value;
  final entries = ref.watch(hoursEntriesProvider).value;
  final payments = ref.watch(paymentsProvider).value;
  final settings = ref.watch(projectsSettingsProvider);
  final rates = ref.watch(fxRatesProvider);
  if (companies == null ||
      projects == null ||
      entries == null ||
      payments == null ||
      settings.isLoading ||
      (rates.isLoading && !rates.hasValue)) {
    return null;
  }
  return ProjectsFigures(
    currency: ref.watch(projectsCurrencyProvider),
    today: ref.watch(todayProvider),
    work: companiesWork(
      companies: companies,
      projects: projects,
      entries: entries,
      payments: payments,
    ),
    rates: rates.value,
  );
});

/// What [scope]'s charts draw, in the picked currency. Null while the
/// figures load, for a company or project that isn't here, and for the
/// overview while a rate is missing; a company's and a project's stay in
/// the company's own currency until then, as the rest of their pages
/// ([companyMoneyProvider]).
final projectsSeriesProvider = Provider.family<ProjectsSeries?, ProjectsScope>((
  ref,
  scope,
) {
  final figures = ref.watch(projectsFiguresProvider);
  if (figures == null) return null;
  if (scope.isOverview) return figures.overviewSeries;
  double factorOf(CompanyWork work) =>
      ref.watch(companyMoneyProvider(work.company.currency)).factor;
  if (scope.companyId case final id?) {
    return switch (figures.workOf(id)) {
      final work? => ProjectsSeries.ofCompany(work, factor: factorOf(work)),
      null => null,
    };
  }
  for (final work in figures.work) {
    for (final project in work.projects) {
      if (project.id == scope.projectId) {
        return ProjectsSeries.ofProject(work, project, factor: factorOf(work));
      }
    }
  }
  return null;
});
