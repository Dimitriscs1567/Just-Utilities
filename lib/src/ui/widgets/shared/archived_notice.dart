import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/project.dart';
import 'empty_state.dart';

/// The page shown instead of a form for something that's locked because
/// [project] is archived: it says so and leads to the project's page, where
/// it can be unarchived.
class ArchivedNotice extends StatelessWidget {
  const ArchivedNotice({
    required this.project,
    required this.message,
    super.key,
  });

  final Project project;

  /// "Unarchive it to change its hours."
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Projects')),
    body: EmptyState(
      icon: Icons.archive_outlined,
      title: '${project.name} is archived',
      message: message,
      action: FilledButton(
        onPressed: () => context.go(
          '/projects/companies/${project.companyId}/projects/${project.id}',
        ),
        child: Text('Open ${project.name}'),
      ),
    ),
  );
}
