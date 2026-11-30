import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../theme/app_theme.dart';

/// One bar a month in the app's style: amber up, red down, values on the
/// left (written by [value]), a few months below, and a touched bar's
/// month and value.
class MonthBarChart extends ConsumerWidget {
  const MonthBarChart({
    required this.bars,
    required this.value,
    this.height = 180,
    super.key,
  });

  /// In month order.
  final List<(YearMonth, double)> bars;

  /// Writes a value, for the axis (short) and a touched bar (exact).
  final String Function(double value, {required bool axis}) value;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (bars.isEmpty) return SizedBox(height: height);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final finance = FinanceColors.of(context);
    final formats = ref.watch(formatsProvider);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontSize: 11,
    );

    var minY = 0.0;
    var maxY = 0.0;
    for (final (_, y) in bars) {
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
    }
    if (minY == maxY) maxY = 1;
    final pad = (maxY - minY) * 0.08;
    minY = minY < 0 ? minY - pad : 0;
    maxY += pad;
    // The first, middle and last months are named below.
    final named = {0, (bars.length - 1) ~/ 2, bars.length - 1};

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final room = math.max(0.0, constraints.maxWidth - 56);
          final width = (room / bars.length * 0.6).clamp(1.5, 16.0);
          return BarChart(
            BarChartData(
              minY: minY,
              maxY: maxY,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: scheme.outlineVariant, strokeWidth: 0.6),
              ),
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(y: 0, color: scheme.outline, strokeWidth: 1),
                ],
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 56,
                    minIncluded: false,
                    maxIncluded: false,
                    getTitlesWidget: (y, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(value(y, axis: true), style: small),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    getTitlesWidget: (x, meta) {
                      final index = x.toInt();
                      if (!named.contains(index)) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        meta: meta,
                        // The first and last months stay inside the chart.
                        fitInside: SideTitleFitInsideData.fromTitleMeta(
                          meta,
                          distanceFromEdge: 0,
                        ),
                        child: Text(
                          formats.axisDate(
                            bars[index].$1.firstDay,
                            short: false,
                          ),
                          style: small,
                        ),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  maxContentWidth: 220,
                  getTooltipColor: (_) => scheme.inverseSurface,
                  getTooltipItem: (group, index, rod, _) => BarTooltipItem(
                    '${formats.month(bars[index].$1)}\n'
                    '${value(rod.toY, axis: false)}',
                    TextStyle(color: scheme.onInverseSurface, fontSize: 12),
                  ),
                ),
              ),
              barGroups: [
                for (final (index, (_, y)) in bars.indexed)
                  BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: y,
                        width: width,
                        color: y < 0 ? finance.loss : scheme.tertiary,
                        borderRadius: BorderRadius.circular(
                          math.min(2, width / 2),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
