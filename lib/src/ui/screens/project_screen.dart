import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/projects/projects_chart.dart';
import '../../models/projects/projects_math.dart';
import '../../providers/projects/projects_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/hours_list.dart';
import '../widgets/shared/name_title.dart';
import '../widgets/shared/paid_bar.dart';
import '../widgets/shared/project_menu.dart';
import '../widgets/shared/project_state.dart';
import '../widgets/shared/projects_charts_section.dart';
import '../widgets/shared/projects_currency_chip.dart';
import '../widgets/shared/projects_deletes.dart';
import '../widgets/shared/rates_note.dart';

/// One project: its company, rate (or fixed price) and start date, what it
/// costs and how much of that is paid, its charts, and its hours by month,
/// its money in the chip's currency. While it's archived its hours are
/// locked and no more can be logged.
class ProjectScreen extends ConsumerStatefulWidget {
  const ProjectScreen({required this.projectId, super.key});

  final int projectId;

  @override
  ConsumerState<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends ConsumerState<ProjectScreen> {
  /// The project last shown, kept on screen while the page slides away
  /// after it was deleted.
  (CompanyStatus, ProjectStatus)? _shown;

  @override
  Widget build(BuildContext context) {
    final figures = ref.watch(projectsFiguresProvider);
    var found = figures?.projectStatus(widget.projectId);
    if (found != null) {
      _shown = found;
    } else if (!(ModalRoute.isCurrentOf(context) ?? true)) {
      found = _shown;
    }
    if (found == null) {
      if (figures == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      return Scaffold(
        appBar: AppBar(title: const Text('Projects')),
        body: EmptyState(
          icon: Icons.search_off,
          title: "This project isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/projects'),
            child: const Text('Back to Projects'),
          ),
        ),
      );
    }

    final (company, status) = found;
    final project = status.project;
    final path =
        '/projects/companies/${company.company.id}/projects/'
        '${project.id}';
    final money = ref.watch(companyMoneyProvider(company.company.currency));
    final scope = ProjectsScope.project(project.id!);
    final charts = ref.watch(projectsChartsProvider(scope)).value;
    return Scaffold(
      appBar: AppBar(
        title: NameTitle(project.name),
        actions: [
          const ProjectsCurrencyChip(),
          ProjectMenu(status: status, company: company, onPage: true),
        ],
      ),
      floatingActionButton: project.isArchived
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.go('$path/hours/new'),
              icon: const Icon(Icons.add),
              label: const Text('Log hours'),
            ),
      body: SafeArea(
        child: CenteredListView(
          bottomPadding: 96,
          children: [
            RatesNote(needed: money.needsRate, missing: money.waiting),
            _Header(status: status, company: company),
            const SizedBox(height: 16),
            if (charts != null && charts.isEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AddProjectsChartButton(scope: scope),
              ),
            ProjectsChartsSection(scope: scope, currency: money.shown.code),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Hours · ${status.entries.length}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (status.entries.isEmpty)
              Text(
                project.isArchived
                    ? 'No hours were logged on it.'
                    : project.hourly
                    ? 'Log the hours you work on it; each one costs its rate.'
                    : "Log the hours you work on it; they don't change its "
                          'price.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              )
            else
              HoursList(
                lines: hoursLines([status]),
                money: money,
                onEdit: (line) => context.go('$path/hours/${line.entry.id}'),
                onDelete: (line) => deleteHours(context, ref, line, money),
              ),
          ],
        ),
      ),
    );
  }
}

/// What the project costs, its company, rate or fixed price and start
/// date, how much is paid, and the day it was archived.
class _Header extends ConsumerWidget {
  const _Header({required this.status, required this.company});

  final ProjectStatus status;
  final CompanyStatus company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final project = status.project;
    final money = ref.watch(companyMoneyProvider(company.company.currency));
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final billing = switch (project.rate) {
      final rate? => '${money.exact(rate)}/h',
      null => 'fixed price',
    };
    final (state, color) = projectState(context, status, money);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${company.company.name} · $billing · from '
              '${formats.date(project.start)}',
              style: secondary,
            ),
            Text(
              money.amount(status.price),
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            PaidBar(
              fraction: status.paidFraction,
              full: status.paidInFull || status.ahead > 0,
            ),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: formats.hours(status.hours)),
                  if (status.left > 0)
                    TextSpan(text: ' · ${money.amount(status.paid)} paid'),
                  if (status.price > 0 || status.ahead > 0) ...[
                    const TextSpan(text: ' · '),
                    TextSpan(
                      text: state,
                      style: TextStyle(color: color),
                    ),
                  ],
                ],
              ),
              style: secondary,
            ),
            if (project.archived case final date?)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.archive_outlined,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text('Archived ${formats.date(date)}', style: secondary),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
