import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/projects_math.dart';
import '../../../providers/projects/projects_providers.dart';
import '../../../providers/shared/formats_providers.dart';
import '../shared/paid_bar.dart';
import '../shared/project_menu.dart';
import '../shared/project_state.dart';

/// An open project on its company's Projects tab: its start date, hours and
/// price, a paid bar, what's left or "Paid in full", and its ⋮ (Edit,
/// Archive, Delete). It opens the project's page.
class ProjectRow extends ConsumerWidget {
  const ProjectRow({required this.status, required this.company, super.key});

  final ProjectStatus status;
  final CompanyStatus company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final project = status.project;
    final money = ref.watch(companyMoneyProvider(company.company.currency));
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final details = [
      'From ${formats.date(project.start)}',
      if (project.hourly) ...[
        formats.hours(status.hours),
        money.amount(status.price),
      ] else ...[
        'fixed price ${money.amount(project.fixedPrice!)}',
        if (status.hours > 0) formats.hours(status.hours),
      ],
    ];
    final (state, color) = projectState(context, status, money);
    return InkWell(
      onTap: () => context.go(_path(status)),
      child: Padding(
        padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8, right: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(project.name, style: theme.textTheme.bodyLarge),
                  Text(details.join(' · '), style: secondary),
                  const SizedBox(height: 6),
                  PaidBar(
                    fraction: status.paidFraction,
                    full: status.paidInFull || status.ahead > 0,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              state,
              style: theme.textTheme.bodyMedium?.copyWith(color: color),
            ),
            ProjectMenu(status: status, company: company),
          ],
        ),
      ),
    );
  }
}

/// An archived project on its company's Projects tab: what it cost and the
/// day it was archived, and its ⋮ (Unarchive). It opens the project's page.
class ArchivedProjectRow extends ConsumerWidget {
  const ArchivedProjectRow({
    required this.status,
    required this.company,
    super.key,
  });

  final ProjectStatus status;
  final CompanyStatus company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final project = status.project;
    final price = ref
        .watch(companyMoneyProvider(company.company.currency))
        .amount(status.price);
    return InkWell(
      onTap: () => context.go(_path(status)),
      child: Padding(
        padding: const EdgeInsets.only(left: 16, top: 6, bottom: 6, right: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(project.name, style: theme.textTheme.bodyLarge),
                  Text(
                    '$price · archived ${formats.date(project.archived!)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            ProjectMenu(status: status, company: company),
          ],
        ),
      ),
    );
  }
}

/// The page of [status]'s project.
String _path(ProjectStatus status) =>
    '/projects/companies/${status.project.companyId}/projects/'
    '${status.project.id}';
