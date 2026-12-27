import 'package:material_ui/material_ui.dart';

/// Stands where a row's ⋮ would be when the row can't be changed; tapping
/// it, or pointing at it, says why ([reason]).
class RowLock extends StatelessWidget {
  const RowLock({required this.reason, super.key});

  /// "App is archived, so its hours can't be changed".
  final String reason;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: reason,
    triggerMode: TooltipTriggerMode.tap,
    // Long enough to read it after a tap.
    showDuration: const Duration(seconds: 4),
    // A long reason would reach the screen's edges on a phone.
    margin: const EdgeInsets.symmetric(horizontal: 16),
    // As wide as the ⋮ of the rows around it.
    child: IconButton(
      onPressed: null,
      iconSize: 18,
      disabledColor: Theme.of(context).colorScheme.onSurfaceVariant,
      icon: const Icon(Icons.lock_outline),
    ),
  );
}
