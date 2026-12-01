import 'package:material_ui/material_ui.dart';

enum _RowAction { edit, delete }

/// A row's ⋮ with Edit and Delete (in red); only Edit without [onDelete].
class RowMenu extends StatelessWidget {
  const RowMenu({
    required this.tooltip,
    required this.onEdit,
    this.onDelete,
    super.key,
  });

  /// "Project options".
  final String tooltip;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => PopupMenuButton<_RowAction>(
    tooltip: tooltip,
    onSelected: (action) => switch (action) {
      _RowAction.edit => onEdit(),
      _RowAction.delete => onDelete?.call(),
    },
    itemBuilder: (context) => [
      const PopupMenuItem(value: _RowAction.edit, child: Text('Edit')),
      if (onDelete != null)
        PopupMenuItem(
          value: _RowAction.delete,
          child: Text(
            'Delete',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
    ],
  );
}
