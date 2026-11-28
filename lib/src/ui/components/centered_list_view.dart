import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A list whose content is at most [maxWidth] wide and centered on wide
/// screens, while it still scrolls (and shows its scrollbar) across the
/// whole width.
class CenteredListView extends StatelessWidget {
  const CenteredListView({
    required this.children,
    this.maxWidth = 720,
    this.physics,
    this.bottomPadding = 16,
    super.key,
  });

  final List<Widget> children;
  final double maxWidth;
  final ScrollPhysics? physics;

  /// Room below the last child, e.g. for a floating action button.
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.max(16.0, (constraints.maxWidth - maxWidth) / 2);
        return ListView(
          physics: physics,
          padding: EdgeInsets.fromLTRB(side, 8, side, bottomPadding),
          children: children,
        );
      },
    );
  }
}
