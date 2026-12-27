import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/projects/projects_chart.dart';
import '../../models/projects/projects_math.dart';
import '../../providers/projects/projects_providers.dart';
import '../widgets/company_screen/payments_list.dart';
import '../widgets/company_screen/project_row.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/hours_list.dart';
import '../widgets/shared/name_title.dart';
import '../widgets/shared/paid_bar.dart';
import '../widgets/shared/projects_charts_section.dart';
import '../widgets/shared/projects_currency_chip.dart';
import '../widgets/shared/projects_deletes.dart';
import '../widgets/shared/rates_note.dart';

/// A company page's tabs.
enum CompanyTab {
  projects('Projects'),
  hours('Hours'),
  payments('Payments');

  const CompanyTab(this.title);

  final String title;
}

enum _CompanyAction { edit, delete }

/// One company: its Projects tab (what it owes, its open projects in start
/// order or its archived ones, its charts), its Hours tab (every line of
/// hours by month) and its Payments tab (its payments by month), each with
/// its own button: hours and payments need an open project. Its money is in
/// the chip's currency.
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
    final hasOpen = status.open.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: NameTitle(company.name),
        actions: [
          const ProjectsCurrencyChip(),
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
        CompanyTab.hours when hasOpen => FloatingActionButton.extended(
          onPressed: () => context.go('$path/hours/new'),
          icon: const Icon(Icons.add),
          label: const Text('Log hours'),
        ),
        CompanyTab.payments when hasOpen => FloatingActionButton.extended(
          onPressed: () => context.go('$path/payments/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add payment'),
        ),
        _ => null,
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

class _ProjectsTab extends ConsumerStatefulWidget {
  const _ProjectsTab({required this.status});

  final CompanyStatus status;

  @override
  ConsumerState<_ProjectsTab> createState() => _ProjectsTabState();
}

class _ProjectsTabState extends ConsumerState<_ProjectsTab> {
  /// Whether the switch is on the archived projects; it shows only while
  /// there are some.
  bool _onArchived = false;

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final theme = Theme.of(context);
    final company = status.company;
    final money = ref.watch(companyMoneyProvider(company.currency));
    final scope = ProjectsScope.company(company.id!);
    final charts = ref.watch(projectsChartsProvider(scope)).value;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final open = status.open;
    final archived = status.archived;
    final showArchived = _onArchived && archived.isNotEmpty;
    return CenteredListView(
      bottomPadding: 96,
      children: [
        RatesNote(needed: money.needsRate, missing: money.waiting),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Still owed', style: secondary),
                Text(
                  money.amount(status.owed),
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
                    '${money.amount(status.paidOfPrice)} of '
                        '${money.amount(status.price)} paid',
                    if (status.ahead > 0)
                      '${money.amount(status.ahead)} paid ahead',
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
                    'Each payment ${company.name} makes belongs to its '
                    'projects: the oldest first, or the ones you choose.',
                    style: secondary,
                  ),
                ],
              ),
            ),
          )
        else ...[
          if (archived.isNotEmpty) ...[
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text('Open · ${open.length}'),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Archived · ${archived.length}'),
                ),
              ],
              selected: {showArchived},
              onSelectionChanged: (selected) =>
                  setState(() => _onArchived = selected.single),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (archived.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Text(
                      'Projects · ${open.length}',
                      style: theme.textTheme.titleMedium,
                    ),
                  )
                else
                  const SizedBox(height: 4),
                if (!showArchived && open.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Text(
                      'No open projects. Add one, or unarchive one to work on '
                      'it again.',
                      style: secondary,
                    ),
                  ),
                for (final (index, project)
                    in (showArchived ? archived : open).indexed) ...[
                  if (index > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  if (showArchived)
                    ArchivedProjectRow(status: project, company: status)
                  else
                    ProjectRow(status: project, company: status),
                ],
                const SizedBox(height: 4),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (charts != null && charts.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AddProjectsChartButton(scope: scope),
          ),
        ProjectsChartsSection(scope: scope, currency: money.shown.code),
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
        message: status.open.isEmpty
            ? 'Add a project, then log the hours you work on it.'
            : "Log the hours you work on ${company.name}'s projects.",
      );
    }
    final money = ref.watch(companyMoneyProvider(company.currency));
    return CenteredListView(
      bottomPadding: 96,
      children: [
        RatesNote(needed: money.needsRate, missing: money.waiting),
        HoursList(
          lines: lines,
          money: money,
          showProject: true,
          onEdit: (line) => context.go(
            '/projects/companies/${company.id}/hours/${line.entry.id}',
          ),
          onDelete: (line) => deleteHours(context, ref, line, money),
        ),
      ],
    );
  }
}

class _PaymentsTab extends ConsumerWidget {
  const _PaymentsTab({required this.status});

  final CompanyStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final company = status.company;
    if (status.payments.isEmpty) {
      return EmptyState(
        icon: Icons.payments_outlined,
        title: 'No payments yet',
        message: status.open.isEmpty
            ? 'Add a project first: a payment belongs to the projects it '
                  'pays.'
            : 'Add what ${company.name} pays you. It goes to the oldest '
                  'projects first, or to the ones you choose.',
      );
    }
    final money = ref.watch(companyMoneyProvider(company.currency));
    return CenteredListView(
      bottomPadding: 96,
      children: [
        RatesNote(needed: money.needsRate, missing: money.waiting),
        PaymentsList(status: status),
      ],
    );
  }
}
