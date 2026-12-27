import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/projects/projects_chart.dart';
import '../../models/projects/projects_math.dart';
import '../../providers/projects/projects_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../widgets/company_screen/payments_list.dart';
import '../widgets/company_screen/project_row.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/hours_list.dart';
import '../widgets/shared/paid_bar.dart';
import '../widgets/shared/projects_charts_section.dart';
import '../widgets/shared/projects_deletes.dart';

/// A company page's tabs.
enum CompanyTab {
  projects('Projects'),
  hours('Hours'),
  payments('Payments');

  const CompanyTab(this.title);

  final String title;
}

enum _CompanyAction { edit, delete }

/// One company: its Projects tab (what it owes, its projects in start
/// order, its charts), its Hours tab (every line of hours by month) and its
/// Payments tab (its payments by month), each with its own button.
class CompanyScreen extends ConsumerStatefulWidget {
  const CompanyScreen({
    required this.companyId,
    this.initialTab = CompanyTab.projects,
    super.key,
  });

  final int companyId;

  /// The tab it opens on (Hours under a line of hours' form, Payments under
  /// a payment's, so closing the form leads back to it).
  final CompanyTab initialTab;

  @override
  ConsumerState<CompanyScreen> createState() => _CompanyScreenState();
}

class _CompanyScreenState extends ConsumerState<CompanyScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(
    length: CompanyTab.values.length,
    vsync: this,
    initialIndex: widget.initialTab.index,
  )..addListener(() => setState(() {}));

  /// The company last shown, kept on screen while the page slides away
  /// after it was deleted.
  CompanyStatus? _shown;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final figures = ref.watch(projectsFiguresProvider);
    var status = figures?.companyStatus(widget.companyId);
    if (status != null) {
      _shown = status;
    } else if (!(ModalRoute.isCurrentOf(context) ?? true)) {
      status = _shown;
    }
    if (status == null) {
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
          title: "This company isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/projects'),
            child: const Text('Back to Projects'),
          ),
        ),
      );
    }

    final company = status.company;
    final path = '/projects/companies/${company.id}';
    final tab = CompanyTab.values[_tabs.index];
    final hasProjects = status.projects.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(company.name),
        actions: [
          PopupMenuButton<_CompanyAction>(
            tooltip: 'Company options',
            onSelected: (action) => switch (action) {
              _CompanyAction.edit => context.go('$path/edit'),
              _CompanyAction.delete => _delete(status!),
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _CompanyAction.edit,
                child: Text('Edit company'),
              ),
              PopupMenuItem(
                value: _CompanyAction.delete,
                child: Text('Delete company'),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: [for (final tab in CompanyTab.values) Tab(text: tab.title)],
        ),
      ),
      floatingActionButton: switch (tab) {
        CompanyTab.projects => FloatingActionButton.extended(
          onPressed: () => context.go('$path/projects/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add project'),
        ),
        CompanyTab.hours when hasProjects => FloatingActionButton.extended(
          onPressed: () => context.go('$path/hours/new'),
          icon: const Icon(Icons.add),
          label: const Text('Log hours'),
        ),
        CompanyTab.hours => null,
        CompanyTab.payments => FloatingActionButton.extended(
          onPressed: () => context.go('$path/payments/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add payment'),
        ),
      },
      body: SafeArea(
        child: TabBarView(
          controller: _tabs,
          children: [
            _ProjectsTab(status: status),
            _HoursTab(status: status),
            _PaymentsTab(status: status),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(CompanyStatus status) {
    final router = GoRouter.of(context);
    return deleteCompany(
      context,
      ref,
      status,
      leave: () => router.go('/projects'),
    );
  }
}

class _ProjectsTab extends ConsumerWidget {
  const _ProjectsTab({required this.status});

  final CompanyStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final company = status.company;
    final code = company.currency.code;
    final scope = ProjectsScope.company(company.id!);
    final charts = ref.watch(projectsChartsProvider(scope)).value;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return CenteredListView(
      bottomPadding: 96,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Still owed · $code', style: secondary),
                Text(
                  formats.amount(status.owed, code),
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                PaidBar(
                  fraction: status.paidFraction,
                  full: status.owed == 0 && status.price > 0,
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    '${formats.amount(status.paid, code)} of '
                        '${formats.amount(status.price, code)} paid',
                    if (status.ahead > 0)
                      '${formats.amount(status.ahead, code)} paid ahead',
                  ].join(' · '),
                  style: secondary,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (status.projects.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add your first project',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'A project is billed by the hour or at a fixed price. '
                    "${company.name}'s payments can each be for some of its "
                    'projects; the rest fills them in the order they '
                    'started.',
                    style: secondary,
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                  child: Text(
                    'Projects · ${status.projects.length}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                for (final (index, project) in status.projects.indexed) ...[
                  if (index > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  ProjectRow(status: project, company: company),
                ],
                const SizedBox(height: 4),
              ],
            ),
          ),
        const SizedBox(height: 16),
        if (charts != null && charts.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AddProjectsChartButton(scope: scope),
          ),
        ProjectsChartsSection(scope: scope, currency: code),
      ],
    );
  }
}

class _HoursTab extends ConsumerWidget {
  const _HoursTab({required this.status});

  final CompanyStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final company = status.company;
    final lines = hoursLines(status.projects);
    if (lines.isEmpty) {
      return EmptyState(
        icon: Icons.schedule,
        title: 'No hours yet',
        message: status.projects.isEmpty
            ? 'Add a project, then log the hours you work on it.'
            : "Log the hours you work on ${company.name}'s projects.",
      );
    }
    final code = company.currency.code;
    return CenteredListView(
      bottomPadding: 96,
      children: [
        HoursList(
          lines: lines,
          currency: code,
          showProject: true,
          onEdit: (line) => context.go(
            '/projects/companies/${company.id}/hours/${line.entry.id}',
          ),
          onDelete: (line) => deleteHours(context, ref, line, code),
        ),
      ],
    );
  }
}

class _PaymentsTab extends StatelessWidget {
  const _PaymentsTab({required this.status});

  final CompanyStatus status;

  @override
  Widget build(BuildContext context) {
    final company = status.company;
    if (status.payments.isEmpty) {
      return EmptyState(
        icon: Icons.payments_outlined,
        title: 'No payments yet',
        message:
            'Add what ${company.name} pays you, for the projects you pick; '
            'money without a project fills them in the order they started.',
      );
    }
    return CenteredListView(
      bottomPadding: 96,
      children: [PaymentsList(status: status)],
    );
  }
}
