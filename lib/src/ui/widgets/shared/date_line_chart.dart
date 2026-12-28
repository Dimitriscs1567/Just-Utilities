import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/shared/local_date.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';

/// One line of a [DateLineChart].
class DateLine {
  const DateLine({
    required this.label,
    required this.points,
    required this.color,
    this.dashed = false,
    this.steps = false,
    this.dots = false,
    this.dotsOnly = false,
  });

  /// Its name in the touch tooltip.
  final String label;
  final List<(LocalDate, double)> points;
  final Color color;
  final bool dashed;

  /// Drawn as steps (a total that changes on given days).
  final bool steps;

  /// A dot on every point.
  final bool dots;

  /// Only the dots, no line (e.g. purchases over a price line).
  final bool dotsOnly;
}

double _x(LocalDate date) =>
    date.startUtc.millisecondsSinceEpoch / Duration.millisecondsPerDay;

LocalDate _date(double x) => LocalDate.fromDateTime(
  DateTime.fromMillisecondsSinceEpoch(
    (x * Duration.millisecondsPerDay).round(),
    isUtc: true,
  ),
);

/// A line chart over dates in the app's style: horizontal grid lines,
/// values on the left (written by [value]), a few dates below, and every
/// line's value at a touched (or hovered) day.
class DateLineChart extends ConsumerWidget {
  const DateLineChart({
    required this.lines,
    required this.value,
    this.horizontalLines = const [],
    this.height = 180,
    this.monthly = false,
    super.key,
  });

  final List<DateLine> lines;

  /// Writes a y value, for the axis (whole) and the tooltip (exact).
  final String Function(double value, {required bool axis}) value;
  final List<HorizontalLine> horizontalLines;
  final double height;

  /// Whether the points are months (each on its first day): the dates
  /// below are months, and a touched point says its month (Oct 2026).
  final bool monthly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final points = [for (final line in lines) ...line.points];
    if (points.isEmpty) return SizedBox(height: height);

    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    for (final (date, y) in points) {
      minX = math.min(minX, _x(date));
      maxX = math.max(maxX, _x(date));
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
    }
    for (final line in horizontalLines) {
      minY = math.min(minY, line.y);
      maxY = math.max(maxY, line.y);
    }
    if (maxX == minX) {
      minX -= 1;
      maxX += 1;
    }
    final pad = maxY == minY ? (maxY.abs() * 0.05 + 1) : (maxY - minY) * 0.08;
    minY -= pad;
    maxY += pad;
    final short = !monthly && maxX - minX <= 120;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontSize: 11,
    );

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX,
          minY: minY,
          maxY: maxY,
          clipData: const FlClipData.all(),
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: theme.colorScheme.outlineVariant,
              strokeWidth: 0.6,
            ),
          ),
          extraLinesData: ExtraLinesData(horizontalLines: horizontalLines),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              // Only the regular steps: the axis ends would crowd them.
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
                minIncluded: false,
                maxIncluded: false,
                interval: math.max(1, (maxX - minX) / 3),
                getTitlesWidget: (x, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(
                    formats.axisDate(_date(x), short: short),
                    style: small,
                  ),
                ),
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              maxContentWidth: 220,
              getTooltipColor: (_) => theme.colorScheme.inverseSurface,
              getTooltipItems: (spots) => [
                for (final (index, spot) in spots.indexed)
                  LineTooltipItem(
                    [
                      if (index == 0)
                        monthly
                            ? formats.month(YearMonth.of(_date(spot.x)))
                            : formats.date(_date(spot.x)),
                      '${lines[spot.barIndex].label}: '
                          '${value(spot.y, axis: false)}',
                    ].join('\n'),
                    TextStyle(
                      color: theme.colorScheme.onInverseSurface,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            for (final line in lines)
              LineChartBarData(
                spots: [
                  for (final (date, y) in line.points) FlSpot(_x(date), y),
                ],
                color: line.dotsOnly ? Colors.transparent : line.color,
                barWidth: line.dotsOnly ? 0 : (line.dashed ? 1.5 : 2),
                dashArray: line.dashed ? const [4, 3] : null,
                isStepLineChart: line.steps,
                dotData: FlDotData(
                  show: line.dots || line.dotsOnly,
                  getDotPainter: (spot, percent, bar, index) =>
                      FlDotCirclePainter(
                        radius: line.dotsOnly ? 3.5 : 2.5,
                        color: line.color,
                        strokeWidth: 0,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A row of legend entries under a chart.
class ChartLegend extends StatelessWidget {
  const ChartLegend({required this.items, super.key});

  final List<(Color color, String text, bool dashed)> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 16,
      runSpacing: 4,
      children: [
        for (final (color, text, dashed) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 16,
                height: 8,
                child: CustomPaint(
                  painter: _LegendLine(color: color, dashed: dashed),
                ),
              ),
              const SizedBox(width: 6),
              // A text wider than the chart wraps.
              Flexible(
                child: Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _LegendLine extends CustomPainter {
  const _LegendLine({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      return;
    }
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 3.5, size.width), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LegendLine old) =>
      old.color != color || old.dashed != dashed;
}

/// What a chart says when it has nothing to draw yet.
class ChartMessage extends StatelessWidget {
  const ChartMessage(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
