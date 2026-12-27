import 'package:material_ui/material_ui.dart';

/// Asks before doing something; true when the user chose [action], which is
/// red when it's [destructive].
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: destructive
              ? TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                )
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Asks before deleting something; true when the user chose [action]
/// (Delete, or e.g. Remove).
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
  String action = 'Delete',
}) => confirmAction(
  context,
  title: title,
  message: message,
  action: action,
  destructive: true,
);

/// Asks before leaving a form with changes; true when the user chose
/// Discard.
Future<bool> confirmDiscard(BuildContext context) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Discard changes?'),
      content: const Text("What you've typed won't be saved."),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep editing'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Discard'),
        ),
      ],
    ),
  );
  return discard ?? false;
}
