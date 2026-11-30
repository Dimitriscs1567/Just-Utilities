import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

/// How much of a price is paid, as a thin bar: indigo, green once it's paid
/// in full.
class PaidBar extends StatelessWidget {
  const PaidBar({required this.fraction, this.full = false, super.key});

  /// 0 to 1.
  final double fraction;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: LinearProgressIndicator(
        value: fraction.clamp(0, 1),
        minHeight: 5,
        color: full ? FinanceColors.of(context).gain : scheme.primary,
        backgroundColor: scheme.surfaceContainerHighest,
      ),
    );
  }
}
