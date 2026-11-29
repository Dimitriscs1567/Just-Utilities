import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/chart_spec.dart';
import '../../../models/yearly_earnings.dart';
import '../../../providers/formats_providers.dart';
import '../../../providers/stocks_providers.dart';
import '../../theme/app_theme.dart';
import 'date_line_chart.dart';
import 'empty_chart_message.dart';
import 'value_charts.dart';

/// One bar per calendar year with what was earned in it, and under the
/// amount the investment's own return in the year; the current year is
/// outlined, as it's "so far".
class YearlyEarningsChart extends ConsumerWidget {
  const YearlyEarningsChart({
    required this.scope,
    required this.currency,
    super.key,
  });

  final ChartScope scope;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final years = ref.watch(yearlyEarningsProvider(scope));
    if (!years.hasValue) return const ChartLoading();
    final list = years.value;
    if (list == null) {
      return const ChartMessage(
        "A year's earnings need its last price; refresh the prices.",
      );
    }
    if (list.isEmpty) return EmptyChartMessage(scope: scope);
    final largest = list.fold(0.0, (most, y) => math.max(most, y.earned.abs()));
    return Column(
      children: [
        for (final year in list.reversed)
          _YearRow(year: year, largest: largest, currency: currency),
      ],
    );
  }
}

class _YearRow extends ConsumerWidget {
  const _YearRow({
    required this.year,
    required this.largest,
    required this.currency,
  });

  final YearEarnings year;
  final double largest;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final color = year.earned < 0
        ? FinanceColors.of(context).loss
        : theme.colorScheme.tertiary;
    final fraction = largest == 0 ? 0.0 : year.earned.abs() / largest;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(
              year.complete ? '${year.year}' : '${year.year} so far',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: math.max(4, constraints.maxWidth * fraction),
                  height: 14,
                  child: CustomPaint(
                    painter: _Bar(color: color, outlined: !year.complete),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 104,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formats.signedMoney(year.earned, currency),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyMedium,
                ),
                if (year.growth case final growth?)
                  Text(
                    formats.signedPercent(growth),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A rounded bar, filled, or outlined with dashes.
class _Bar extends CustomPainter {
  const _Bar({required this.color, required this.outlined});

  final Color color;
  final bool outlined;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(3),
    );
    if (!outlined) {
      canvas.drawRRect(rect, Paint()..color = color);
      return;
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()..addRRect(rect.deflate(0.6));
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Bar old) =>
      old.color != color || old.outlined != outlined;
}
