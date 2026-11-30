import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/backup_file.dart';
import '../../../models/shared/local_date.dart';
import '../../../providers/shared/backup_providers.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/utilities_providers.dart';
import '../../../utils/formatting.dart';

/// Settings → Backup: export everything through the share sheet, and import
/// a backup, which adds what this device doesn't have after saying what
/// that is.
class BackupCard extends ConsumerStatefulWidget {
  const BackupCard({super.key});

  @override
  ConsumerState<BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends ConsumerState<BackupCard> {
  bool _busy = false;

  Future<void> _export(BuildContext tileContext) async {
    final actions = ref.read(backupActionsProvider);
    final messenger = ScaffoldMessenger.of(context);
    final box = tileContext.findRenderObject() as RenderBox?;
    final origin = box == null || !box.hasSize
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      await _whileBusy(() => actions.export(origin: origin));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't export the backup. Try again.")),
      );
    }
  }

  Future<void> _import() async {
    final actions = ref.read(backupActionsProvider);
    final messenger = ScaffoldMessenger.of(context);
    void failed() => messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't import the backup. Try again.")),
    );

    final PendingImport? pending;
    try {
      pending = await _whileBusy(actions.pickImport);
    } on BackupException catch (error) {
      if (mounted) await _tell("Can't import this file", error.message);
      return;
    } catch (_) {
      failed();
      return;
    }
    if (pending == null || !mounted) return;
    if (pending.isEmpty) {
      await _tell(
        'Nothing to import',
        'This device already has everything in this backup.',
      );
      return;
    }
    if (!await _confirm(pending) || !mounted) return;
    try {
      final added = await _whileBusy(pending.apply);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            added.isEmpty
                ? 'Nothing was imported: this device has it all now.'
                : 'Imported ${joinWithAnd(added)}',
          ),
        ),
      );
    } catch (_) {
      failed();
    }
  }

  /// Shows the card busy while [work] runs (not while a dialog waits for
  /// an answer).
  Future<T> _whileBusy<T>(Future<T> Function() work) async {
    setState(() => _busy = true);
    try {
      return await work();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Says what importing [pending] does; true to go ahead.
  Future<bool> _confirm(PendingImport pending) async {
    final formats = ref.read(formatsProvider);
    final madeAt = pending.madeAt;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final muted = theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
        return AlertDialog(
          title: const Text('Import this backup?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (madeAt != null) ...[
                  Text(
                    'Made on '
                    '${formats.date(LocalDate.fromDateTime(madeAt.toLocal()))}.',
                    style: muted,
                  ),
                  const SizedBox(height: 12),
                ],
                const Text("It adds what this device doesn't have yet:"),
                for (final line in pending.adds)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, top: 4),
                    child: Text('•  $line'),
                  ),
                if (pending.alreadyHere.isNotEmpty ||
                    pending.leftOut.isNotEmpty)
                  const SizedBox(height: 12),
                if (pending.alreadyHere.isNotEmpty)
                  Text(
                    'Already here, left as they are: '
                    '${joinWithAnd(pending.alreadyHere)}.',
                    style: muted,
                  ),
                for (final (index, line) in pending.leftOut.indexed) ...[
                  if (index > 0 || pending.alreadyHere.isNotEmpty)
                    const SizedBox(height: 4),
                  Text('Left out: $line', style: muted),
                ],
                const SizedBox(height: 12),
                const Text('Nothing on this device is removed or changed.'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Import'),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  Future<void> _tell(String title, String message) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(backupSummaryProvider);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (_busy)
            const LinearProgressIndicator(minHeight: 2)
          else
            const SizedBox(height: 2),
          Builder(
            builder: (tileContext) => ListTile(
              enabled: !_busy,
              leading: const Icon(Icons.share),
              title: const Text('Export backup'),
              subtitle: Text(switch (summary) {
                null => ' ',
                [] => 'Nothing to export yet',
                final items => items.join(', '),
              }),
              onTap: () => _export(tileContext),
            ),
          ),
          ListTile(
            enabled: !_busy,
            leading: const Icon(Icons.file_open),
            title: const Text('Import backup'),
            subtitle: const Text("Adds what this device doesn't have"),
            onTap: _import,
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
