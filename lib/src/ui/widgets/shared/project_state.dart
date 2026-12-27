import 'package:material_ui/material_ui.dart';

import '../../../models/projects/projects_math.dart';
import '../../../utils/formatting.dart';
import '../../theme/app_theme.dart';

/// How a project stands, and its color: "€370 left", "Paid in full", "€250
/// paid ahead", or "No hours yet" while it costs nothing.
(String text, Color color) projectState(
  BuildContext context,
  Formats formats,
  ProjectStatus status,
  String currency,
) {
  final scheme = Theme.of(context).colorScheme;
  final gain = FinanceColors.of(context).gain;
  if (status.ahead > 0) {
    return ('${formats.amount(status.ahead, currency)} paid ahead', gain);
  }
  if (status.paidInFull) return ('Paid in full', gain);
  return status.price > 0
      ? ('${formats.amount(status.left, currency)} left', scheme.tertiary)
      : ('No hours yet', scheme.onSurfaceVariant);
}
