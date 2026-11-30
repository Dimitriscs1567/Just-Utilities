import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/company.dart';
import '../../../models/projects/projects_math.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../theme/app_theme.dart';
import '../shared/paid_bar.dart';
import '../shared/projects_deletes.dart';
import '../shared/row_menu.dart';

/// A project on its company's Projects tab: its start date, hours and
/// price, a paid bar, what's left or "Paid in full", and a ⋮ with Edit and
/// Delete. It opens the project's page.
class ProjectRow extends ConsumerWidget {
  const ProjectRow({required this.status, required this.company, super.key});

  final ProjectStatus status;
  final Company company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final finance = FinanceColors.of(context);
    final project = status.project;
    final code = company.currency.code;
    final path = '/projects/companies/${company.id}/projects/${project.id}';
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final details = [
      'From ${formats.date(project.start)}',
      if (project.hourly) ...[
        formats.hours(status.hours),
        formats.amount(status.price, code),
      ] else ...[
        'fixed price ${formats.amount(project.fixedPrice!, code)}',
        if (status.hours > 0) formats.hours(status.hours),
      ],
    ];
    final (state, color) = status.paidInFull
        ? ('Paid in full', finance.gain)
        : status.price > 0
        ? (
            '${formats.amount(status.left, code)} left',
            theme.colorScheme.tertiary,
          )
        : ('No hours yet', theme.colorScheme.onSurfaceVariant);
    return InkWell(
      onTap: () => context.go(path),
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
                    full: status.paidInFull,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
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
