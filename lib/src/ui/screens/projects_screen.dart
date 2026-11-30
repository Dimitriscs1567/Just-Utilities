import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/projects/projects_chart.dart';
import '../../providers/projects/project_actions.dart';
import '../../providers/projects/projects_providers.dart';
import '../widgets/projects_screen/company_card.dart';
import '../widgets/projects_screen/projects_totals_card.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/currency_chip.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/projects_charts_section.dart';
import '../widgets/shared/rates_note.dart';

/// Projects' overview: the totals in the chip's currency, a card per
/// company with its projects, "Add company", the charts, and "Log hours".
class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  static const _scope = ProjectsScope.overview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figures = ref.watch(projectsFiguresProvider);
    final currency = ref.watch(projectsCurrencyProvider);
    final charts = ref.watch(projectsChartsProvider(_scope)).value;
    final hasProjects =
        figures?.work.any((company) => company.projects.isNotEmpty) ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Projects'),
        actions: [
          CurrencyChip(
            current: currency,
            onSelected: ref.read(projectActionsProvider).setCurrency,
          ),
        ],
      ),
      floatingActionButton: hasProjects
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/projects/hours/new'),
              icon: const Icon(Icons.add),
              label: const Text('Log hours'),
            )
          : null,
      body: SafeArea(
        child: switch (figures) {
          null => const Center(child: CircularProgressIndicator()),
          final figures when figures.work.isEmpty => EmptyState(
            icon: Icons.work_outline,
            title: 'Add your first company',
            message:
                'Add a company you work for, then its projects, the hours '
                'you work on them and the payments it makes.',
            action: FilledButton(
              onPressed: () => context.go('/projects/companies/new'),
              child: const Text('Add company'),
            ),
          ),
          final figures => CenteredListView(
            bottomPadding: 96,
            children: [
              RatesNote(
                needed: ref.watch(projectsNeedRatesProvider),
                missing: figures.missingRates,
              ),
              if (figures.totals case final totals?) ...[
                ProjectsTotalsCard(totals: totals, currency: currency.code),
                const SizedBox(height: 12),
              ],
              for (final status in figures.statuses) ...[
                CompanyCard(status: status),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/projects/companies/new'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add company'),
                  ),
                  if (charts != null && charts.isEmpty)
                    const AddProjectsChartButton(scope: _scope),
                ],
              ),
              const SizedBox(height: 16),
              ProjectsChartsSection(scope: _scope, currency: currency.code),
            ],
          ),
        },
      ),
    );
  }
}
