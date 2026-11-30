import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/shared/utility.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/home_providers.dart';
import '../../providers/shared/utilities_providers.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/utility_icon.dart';

/// Every utility, to tick the ones to put on home; Add puts them there and
/// goes back home. Those already on home show greyed, "On home", and can't
/// be ticked.
class AddUtilitiesScreen extends ConsumerStatefulWidget {
  const AddUtilitiesScreen({super.key});

  @override
  ConsumerState<AddUtilitiesScreen> createState() => _AddUtilitiesScreenState();
}

class _AddUtilitiesScreenState extends ConsumerState<AddUtilitiesScreen> {
  final _picked = <Utility>{};

  Future<void> _add() async {
    final home = ref.read(homeUtilitiesProvider.notifier);
    await home.add([
      for (final utility in ref.read(utilitiesProvider))
        if (_picked.contains(utility)) utility,
    ]);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final utilities = ref.watch(utilitiesProvider);
    final onHome = ref.watch(homeUtilitiesProvider);
    final picked = _picked.difference(onHome.toSet());
    return Scaffold(
      appBar: AppBar(title: const Text('Add utilities')),
      floatingActionButton: picked.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _add,
              label: Text('Add ${formats.whole(picked.length)}'),
            ),
      body: SafeArea(
        child: CenteredListView(
          bottomPadding: 96,
          children: [
            for (final (index, utility) in utilities.indexed) ...[
              if (index > 0) const SizedBox(height: 8),
              _UtilityRow(
                utility: utility,
                onHome: onHome.contains(utility),
                picked: picked.contains(utility),
                onPicked: (pick) => setState(
                  () => pick ? _picked.add(utility) : _picked.remove(utility),
                ),
              ),
            ],
            if (utilities.every(onHome.contains)) ...[
              const SizedBox(height: 12),
              Text(
                'Every utility is on home.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A utility with its checkbox; greyed and ticked, "On home", when it's on
/// home already.
class _UtilityRow extends StatelessWidget {
  const _UtilityRow({
    required this.utility,
    required this.onHome,
    required this.picked,
    required this.onPicked,
  });

  final Utility utility;
  final bool onHome;
  final bool picked;
  final ValueChanged<bool> onPicked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        enabled: !onHome,
        onTap: onHome ? null : () => onPicked(!picked),
        contentPadding: const EdgeInsets.only(left: 4, right: 16),
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(
              value: onHome || picked,
              onChanged: onHome ? null : (value) => onPicked(value ?? false),
            ),
            UtilityIcon(utility: utility, enabled: !onHome, size: 20),
          ],
        ),
        title: Text(utility.name),
        subtitle: Text(utility.description),
        trailing: onHome
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  child: Text(
                    'On home',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
