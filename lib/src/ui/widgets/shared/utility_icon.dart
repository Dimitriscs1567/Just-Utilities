import 'package:material_ui/material_ui.dart';

import '../../../models/shared/utility.dart';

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
