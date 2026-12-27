import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/projects_math.dart';
import '../../../providers/projects/project_actions.dart';
import '../../../providers/projects/projects_providers.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../utils/formatting.dart';
import 'confirm_dialog.dart';
import 'projects_deletes.dart';

enum _ProjectAction { edit, archive, unarchive, delete }

/// A project's ⋮: Edit, Archive (greyed, saying why, until it's paid in
/// full) and Delete, the last two asking first; only Unarchive while it's
/// archived.
class ProjectMenu extends ConsumerWidget {
  const ProjectMenu({
    required this.status,
    required this.company,
    this.onPage = false,
    super.key,
  });

  final ProjectStatus status;
  final CompanyStatus company;

  /// Whether it's in the app bar of the project's own page: its items then
  /// say "Edit project", and deleting it goes back to its company's page.
  final bool onPage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final project = status.project;
    final companyPath = '/projects/companies/${project.companyId}';
    String label(String action) => onPage ? '$action project' : action;
    return PopupMenuButton<_ProjectAction>(
      tooltip: 'Project options',
      onSelected: (action) {
        switch (action) {
          case _ProjectAction.edit:
            context.go('$companyPath/projects/${project.id}/edit');
          case _ProjectAction.archive:
            _archive(context, ref);
          case _ProjectAction.unarchive:
            ref.read(projectActionsProvider).unarchiveProject(project);
          case _ProjectAction.delete:
            final router = GoRouter.of(context);
            deleteProject(
              context,
              ref,
              status,
              company,
              leave: onPage ? () => router.go(companyPath) : null,
            );
        }
      },
      itemBuilder: (context) => project.isArchived
          ? [
              PopupMenuItem(
                value: _ProjectAction.unarchive,
                child: Text(label('Unarchive')),
              ),
            ]
          : [
              PopupMenuItem(
                value: _ProjectAction.edit,
                child: Text(label('Edit')),
              ),
              PopupMenuItem(
                value: _ProjectAction.archive,
                enabled: status.canArchive,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label('Archive')),
                    if (!status.canArchive)
                      Text(
                        "Once it's paid in full",
                        style: TextStyle(
                          fontSize: theme.textTheme.bodySmall?.fontSize,
                        ),
                      ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: _ProjectAction.delete,
                child: Text(
                  label('Delete'),
                  style: onPage
                      ? null
                      : TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
    );
  }

  /// Asks, then archives the project. The question names the projects it
  /// shares payments with: those payments are locked too.
  Future<void> _archive(BuildContext context, WidgetRef ref) async {
    final formats = ref.read(formatsProvider);
    final money = ref.read(companyMoneyProvider(company.company.currency));
    final actions = ref.read(projectActionsProvider);
    final project = status.project;
    final shared = [
      for (final payment in company.paymentsOf(project.id!))
        if (payment.projects.length > 1 && company.archivedOf(payment).isEmpty)
          payment,
    ];
    final others = {
      for (final payment in shared)
        for (final part in payment.projects)
          if (part.projectId != project.id)
            ?company.project(part.projectId)?.project.name,
    };
    final payments = switch (shared) {
      [final payment] => 'the ${money.amount(payment.amount)} payment',
      _ => formats.count(shared.length, 'payment', 'payments'),
    };
    final confirmed = await confirmAction(
      context,
      title: 'Archive ${project.name}?',
      message: [
        "It stays in the charts and totals. While it's archived, its hours "
            "and payments can't be changed and no hours can be added.",
        if (shared.isNotEmpty)
          'That includes $payments it shares with '
              '${joinWithAnd([...others])}.',
      ].join('\n\n'),
      action: 'Archive',
    );
    if (confirmed) await actions.archiveProject(project);
  }
}
