import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/projects_math.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../theme/app_theme.dart';
import '../shared/paid_bar.dart';
import '../shared/project_state.dart';
import '../shared/projects_deletes.dart';
import '../shared/row_menu.dart';

/// A company on the overview, in its currency: what it owes, a paid bar,
/// its projects that still owe (each with what's left, a ⋮ with Edit and
/// Delete), and on one grey line the paid-off ones and how many are
/// archived. It opens the company's page; a project opens the project's.
class CompanyCard extends ConsumerWidget {
  const CompanyCard({required this.status, super.key});

  final CompanyStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final finance = FinanceColors.of(context);
    final company = status.company;
    final code = company.currency.code;
    final path = '/projects/companies/${company.id}';
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final owing = [
      for (final project in status.open)
        if (!project.paidInFull) project,
    ];
    final paidOff = [
      for (final project in status.open)
        if (project.paidInFull) project.project.name,
    ];
    final archived = status.archived.length;
    final (owes, owesColor) = status.owed > 0
        ? (
            '${formats.amount(status.owed, code)} owed',
            theme.colorScheme.tertiary,
          )
        : status.ahead > 0
        ? ('${formats.amount(status.ahead, code)} paid ahead', finance.gain)
        : status.price > 0
        ? ('Paid in full', finance.gain)
        : ('', null);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go(path),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        company.name,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      owes,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: owesColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (status.price > 0 || status.paid > 0) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 12),
                  child: PaidBar(
                    fraction: status.paidFraction,
                    full: status.owed == 0,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: Text(
                    [
                      '${formats.amount(status.paidOfPrice, code)} of '
                          '${formats.amount(status.price, code)} paid',
                      // Without anything owed, it's said above.
                      if (status.owed > 0 && status.ahead > 0)
                        '${formats.amount(status.ahead, code)} paid ahead',
                    ].join(' · '),
                    style: secondary,
                  ),
                ),
              ],
              if (status.projects.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('No projects yet', style: secondary),
                ),
              for (final project in owing) ...[
                const Divider(height: 1, endIndent: 12),
                _ProjectLine(status: project, company: status),
              ],
              if (paidOff.isNotEmpty || archived > 0) ...[
                const Divider(height: 1, endIndent: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    [
                      if (paidOff.isNotEmpty)
                        'Paid in full: ${paidOff.join(', ')}',
                      if (archived > 0) '${formats.whole(archived)} archived',
                    ].join(' · '),
                    style: secondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A project that still owes something (or costs nothing yet): its hours
/// and price, and what's left.
class _ProjectLine extends ConsumerWidget {
  const _ProjectLine({required this.status, required this.company});

  final ProjectStatus status;
  final CompanyStatus company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final project = status.project;
    final code = company.company.currency.code;
    final path =
        '/projects/companies/${project.companyId}/projects/${project.id}';
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final (state, color) = projectState(context, formats, status, code);
    return InkWell(
      onTap: () => context.go(path),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(project.name, style: theme.textTheme.bodyLarge),
                  Text(
                    project.hourly
                        ? '${formats.hours(status.hours)} · '
                              '${formats.amount(status.price, code)}'
                        : 'Fixed price · '
                              '${formats.amount(status.price, code)}',
                    style: secondary,
                  ),
                ],
              ),
            ),
            Text(
              state,
              style: theme.textTheme.bodyMedium?.copyWith(color: color),
            ),
            RowMenu(
              tooltip: 'Project options',
              onEdit: () => context.go('$path/edit'),
              onDelete: () => deleteProject(context, ref, status, company),
            ),
          ],
        ),
      ),
    );
  }
}
