import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/year_bar.dart';

/// One year in a chart of years: its name, a bar as long as its share of
/// the largest year, the amount, and under them a line of details.
class FinanceYearRow extends ConsumerWidget {
  const FinanceYearRow({
    required this.label,
    required this.fraction,
    required this.color,
    required this.outlined,
    required this.amount,
    required this.detail,
    super.key,
  });

  /// "2025", "2026 so far".
  final String label;

  /// The bar's length: 0 to 1 of the room it has.
  final double fraction;
  final Color color;

  /// A year that isn't over has an outlined bar.
  final bool outlined;
  final String amount;
  final String detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 92,
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => Align(
                    alignment: Alignment.centerLeft,
                    child: YearBar(
                      width: (constraints.maxWidth * fraction).clamp(
                        4,
                        constraints.maxWidth,
                      ),
                      color: color,
                      outlined: outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(amount, style: theme.textTheme.bodyMedium),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 92),
            child: Text(detail, style: secondary),
          ),
        ],
      ),
    );
  }
}
