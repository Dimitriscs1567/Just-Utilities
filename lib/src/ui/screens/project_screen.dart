import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/projects/projects_chart.dart';
import '../../models/projects/projects_math.dart';
import '../../providers/projects/projects_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/hours_list.dart';
import '../widgets/shared/paid_bar.dart';
import '../widgets/shared/projects_charts_section.dart';
import '../widgets/shared/projects_deletes.dart';

enum _ProjectAction { edit, delete }

/// One project: its company, rate (or fixed price) and start date, what it
/// costs and how much of that is paid, its charts, and its hours by month.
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
    final code = company.company.currency.code;
    final scope = ProjectsScope.project(project.id!);
    final charts = ref.watch(projectsChartsProvider(scope)).value;
    return Scaffold(
      appBar: AppBar(
        title: Text(project.name),
        actions: [
          PopupMenuButton<_ProjectAction>(
            tooltip: 'Project options',
            onSelected: (action) => switch (action) {
              _ProjectAction.edit => context.go('$path/edit'),
              _ProjectAction.delete => _delete(status, company),
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _ProjectAction.edit,
                child: Text('Edit project'),
              ),
              PopupMenuItem(
                value: _ProjectAction.delete,
                child: Text('Delete project'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('$path/hours/new'),
        icon: const Icon(Icons.add),
        label: const Text('Log hours'),
      ),
      body: SafeArea(
        child: CenteredListView(
          bottomPadding: 96,
          children: [
            _Header(status: status, company: company),
            const SizedBox(height: 16),
            if (charts != null && charts.isEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AddProjectsChartButton(scope: scope),
              ),
            ProjectsChartsSection(scope: scope, currency: code),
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
                project.hourly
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
                currency: code,
                onEdit: (line) => context.go('$path/hours/${line.entry.id}'),
                onDelete: (line) => deleteHours(context, ref, line, code),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(ProjectStatus status, CompanyStatus company) {
    final router = GoRouter.of(context);
    return deleteProject(
      context,
      ref,
      status,
      company.company,
      leave: () => router.go('/projects/companies/${company.company.id}'),
    );
  }
}

/// What the project costs, its company, rate or fixed price and start
/// date, and how much is paid.
class _Header extends ConsumerWidget {
  const _Header({required this.status, required this.company});

  final ProjectStatus status;
  final CompanyStatus company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final finance = FinanceColors.of(context);
    final project = status.project;
    final code = company.company.currency.code;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final billing = switch (project.rate) {
      final rate? => '${formats.amount(rate, code)}/h',
      null => 'fixed price',
    };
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
              formats.amount(status.price, code),
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            PaidBar(fraction: status.paidFraction, full: status.paidInFull),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: formats.hours(status.hours)),
                  if (status.paidInFull)
                    TextSpan(
                      text: ' · Paid in full',
                      style: TextStyle(color: finance.gain),
                    )
                  else if (status.price > 0) ...[
                    TextSpan(
                      text: ' · ${formats.amount(status.paid, code)} paid · ',
                    ),
                    TextSpan(
                      text: '${formats.amount(status.left, code)} left',
                      style: TextStyle(color: theme.colorScheme.tertiary),
                    ),
                  ],
                ],
              ),
              style: secondary,
            ),
          ],
        ),
      ),
    );
  }
}
