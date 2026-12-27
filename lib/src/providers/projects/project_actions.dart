import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/projects/company.dart';
import '../../models/projects/hours_entry.dart';
import '../../models/projects/payment.dart';
import '../../models/projects/project.dart';
import '../../models/projects/projects_chart.dart';
import '../../models/projects/projects_settings.dart';
import '../../models/shared/finance_currency.dart';
import '../../repositories/projects/projects_repository.dart';
import '../shared/today_providers.dart';
import 'projects_providers.dart';

final projectActionsProvider = Provider<ProjectActions>(ProjectActions.new);

/// What the Projects screens change.
class ProjectActions {
  ProjectActions(this._ref);

  final Ref _ref;

  ProjectsRepository get _repository => _ref.read(projectsRepositoryProvider);

  /// Saves a new company (returned with its id) or an edited one.
  Future<Company> saveCompany(Company company) =>
      _repository.saveCompany(company);

  /// Deletes the company with its projects, their hours and its payments.
  Future<void> deleteCompany(Company company) =>
      _repository.deleteCompany(company.id!);

  /// Saves a new project (returned with its id) or an edited one; one that
  /// moved to another company takes what was paid for it along.
  Future<Project> saveProject(Project project) =>
      _repository.saveProject(project);

  /// Archives the project, today: it, its hours and its payments can't be
  /// changed until it's unarchived.
  Future<void> archiveProject(Project project) =>
      _repository.archiveProject(project.id!, _ref.read(todayProvider));

  Future<void> unarchiveProject(Project project) =>
      _repository.archiveProject(project.id!, null);

  /// Deletes the project with its hours and what was paid for it.
  Future<void> deleteProject(Project project) =>
      _repository.deleteProject(project.id!);

  Future<HoursEntry> saveHours(HoursEntry entry) =>
      _repository.saveHours(entry);

  Future<void> deleteHours(HoursEntry entry) =>
      _repository.deleteHours(entry.id!);

  Future<Payment> savePayment(Payment payment) =>
      _repository.savePayment(payment);

  Future<void> deletePayment(Payment payment) =>
      _repository.deletePayment(payment.id!);

  /// Replaces [scope]'s charts (their order included).
  Future<void> saveCharts(ProjectsScope scope, List<ProjectsChart> charts) =>
      _repository.saveCharts(scope, charts);

  /// Shows every amount in [currency] from now on.
  Future<void> setCurrency(FinanceCurrency currency) =>
      _repository.saveSettings(ProjectsSettings(currency: currency));

  /// Deletes everything Projects keeps on this device (when it's removed
  /// from home); the exchange rates are shared, so they stay.
  Future<void> deleteEverything() => _repository.deleteAll();
}
