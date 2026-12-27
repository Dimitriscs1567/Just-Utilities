import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../providers/projects/project_actions.dart';
import '../../../providers/projects/projects_providers.dart';
import 'currency_chip.dart';

/// The [CurrencyChip] in the app bar of Projects' overview and of a
/// company's and a project's page: the currency they show every amount in.
/// Picking one changes it on all of them.
class ProjectsCurrencyChip extends ConsumerWidget {
  const ProjectsCurrencyChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => CurrencyChip(
    current: ref.watch(projectsCurrencyProvider),
    onSelected: ref.read(projectActionsProvider).setCurrency,
    shows: 'amounts',
  );
}
