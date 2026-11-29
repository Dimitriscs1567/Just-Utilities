import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatting.dart';
import '../utilities/home_utilities.dart';
import '../utilities/utility.dart';
import 'components/confirm_dialog.dart';

enum _TileAction { moveLeft, moveRight, remove }

/// The launcher: a tile per utility the user added, in their order, and
/// "Add" (always the last tile) to add more.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final home = ref.watch(homeUtilitiesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Just Utilities'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.1,
                ),
                itemCount: home.length + 1,
                itemBuilder: (context, index) => index < home.length
                    ? _UtilityTile(
                        utility: home[index],
                        index: index,
                        count: home.length,
                      )
                    : const _AddTile(),
              ),
            ),
            if (home.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'Add the utilities you use.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A utility's tile: a tap opens it; its ⋮ moves it or removes it.
class _UtilityTile extends ConsumerWidget {
  const _UtilityTile({
    required this.utility,
    required this.index,
    required this.count,
  });

  final Utility utility;

  /// Where it is on home, of [count].
  final int index;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: InkWell(
              onTap: () => context.go(utility.path),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  UtilityIcon(utility: utility),
                  const SizedBox(height: 10),
                  Text(utility.name, style: theme.textTheme.titleSmall),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: PopupMenuButton<_TileAction>(
              tooltip: '${utility.name} options',
              icon: Icon(
                Icons.more_vert,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              onSelected: (action) => _act(context, ref, action),
              itemBuilder: (context) => [
                if (index > 0)
                  const PopupMenuItem(
                    value: _TileAction.moveLeft,
                    child: Text('Move left'),
                  ),
                if (index < count - 1)
                  const PopupMenuItem(
                    value: _TileAction.moveRight,
                    child: Text('Move right'),
                  ),
                PopupMenuItem(
                  value: _TileAction.remove,
                  child: Text(
                    'Remove from home',
                    style: TextStyle(color: scheme.error),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    _TileAction action,
  ) async {
    final home = ref.read(homeUtilitiesProvider.notifier);
    switch (action) {
      case _TileAction.moveLeft:
        await home.move(utility, -1);
      case _TileAction.moveRight:
        await home.move(utility, 1);
      case _TileAction.remove:
        final held = await home.summaryOf(utility);
        if (!context.mounted) return;
        final confirmed = await confirmDelete(
          context,
          title: 'Remove ${utility.name}?',
          message: held.isEmpty
              ? 'It has nothing saved on this device.'
              : 'This deletes ${joinWithAnd(held)} from this device. '
                    "It can't be undone; export a backup first to keep "
                    'them.',
          action: 'Remove',
        );
        if (confirmed) await home.remove(utility);
    }
  }
}

/// A utility's icon on its tinted square, as on its tile; greyed when
/// [enabled] is false.
class UtilityIcon extends StatelessWidget {
  const UtilityIcon({
    required this.utility,
    this.enabled = true,
    this.size = 28,
    super.key,
  });

  final Utility utility;
  final bool enabled;

  /// The icon's size; the square around it grows with it.
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: enabled ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(size / 2),
      ),
      child: Padding(
        padding: EdgeInsets.all(size * 3 / 7),
        child: Icon(
          utility.icon,
          size: size,
          color: enabled
              ? scheme.onPrimaryContainer
              : scheme.onSurface.withValues(alpha: 0.38),
        ),
      ),
    );
  }
}

/// The last tile: a dashed outline with "+ Add", which opens the add
/// screen.
class _AddTile extends StatelessWidget {
  const _AddTile();

  static const _radius = 16.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Tooltip(
      message: 'Add utilities',
      child: CustomPaint(
        painter: _DashedOutline(color: scheme.outline, radius: _radius),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(_radius),
            onTap: () => context.go('/add'),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox.square(
                  dimension: 52,
                  child: Icon(Icons.add, size: 28, color: scheme.primary),
                ),
                const SizedBox(height: 10),
                Text(
                  'Add',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A dashed rounded rectangle around its child.
class _DashedOutline extends CustomPainter {
  const _DashedOutline({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75),
          Radius.circular(radius),
        ),
      );
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 9) {
        canvas.drawPath(metric.extractPath(at, at + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOutline old) =>
      old.color != color || old.radius != radius;
}
