import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/cars/cars_math.dart';
import '../../../models/cars/km.dart';
import '../../../models/cars/tyre_set.dart';
import '../../../models/shared/chart_period.dart';
import '../../../models/shared/dated_amounts.dart';
import '../../../models/shared/local_date.dart';
import '../../../models/shared/year_month.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../providers/shared/today_providers.dart';
import 'allocation_chart.dart' show seriesColors;
import 'date_line_chart.dart';
import 'money_per_month_chart.dart' show chartMonths;
import 'period_line.dart';

/// A set of tyres' color: summer amber, winter indigo, all-year teal, and
/// a past set lighter.
Color tyreColor(ColorScheme scheme, TyreKind kind, {bool past = false}) {
  final color = switch (kind) {
    TyreKind.summer => scheme.tertiary,
    TyreKind.winter => scheme.primary,
    TyreKind.allYear => seriesColors.first,
  };
  return past ? color.withValues(alpha: 0.45) : color;
}

/// What a tyre chart says without tyres, or without fittings.
String _emptyMessage(CarWork work) => work.tyres.isEmpty
    ? 'Add tyres to see this chart.'
    : 'Fit tyres to see this chart.';

/// The car's sets as the tyre charts list them: the current ones (summer,
/// winter, all-year), then the past ones, the latest used first.
List<TyreSet> _sets(CarWork work) => [
  for (final kind in TyreKind.values) ?work.current[kind],
  ...work.past,
];

Color _colorOf(ColorScheme scheme, CarWork work, TyreSet tyre) =>
    tyreColor(scheme, tyre.kind, past: !work.isCurrent(tyre));

/// Each set's km as a bar, current and past: what it had done before it
/// was added (lighter) and what it did here.
class KmPerTyreSetChart extends ConsumerWidget {
  const KmPerTyreSetChart({required this.work, super.key});

  final CarWork work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sets = _sets(work);
    if (sets.isEmpty) return ChartMessage(_emptyMessage(work));
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final km = {for (final tyre in sets) tyre.id: work.tyreKm(tyre)};
    final largest = km.values.fold(0.0, math.max);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final tyre in sets)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tyre.name,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formats.km(km[tyre.id]!),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final total = km[tyre.id]!;
                    final width = largest == 0
                        ? 4.0
                        : math.max(4.0, constraints.maxWidth * total / largest);
                    final before = total == 0
                        ? 0.0
                        : width * tyre.earlierKm / total;
                    final color = _colorOf(theme.colorScheme, work, tyre);
                    return Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: SizedBox(
                          width: width,
                          height: 12,
                          child: Row(
                            children: [
                              ColoredBox(
                                color: color.withValues(alpha: 0.3),
                                child: SizedBox(width: before),
                              ),
                              Expanded(child: ColoredBox(color: color)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (work.isCurrent(tyre))
                      tyre.kind.title
                    else
                      '${tyre.kind.title}, past',
                    if (tyre.earlierKm > 0)
                      '${formats.km(tyre.earlierKm)} before',
                  ].join(' · '),
                  style: secondary,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// [points] from [start] on: the first one at [start], with the value the
/// line had then; all of them without a start.
List<DatedAmount> _from(List<DatedAmount> points, LocalDate? start) {
  if (start == null || points.isEmpty || !points.first.$1.isBefore(start)) {
    return points;
  }
  final after = points.indexWhere((point) => !point.$1.isBefore(start));
  if (after == -1) return [(start, points.last.$2)];
  if (points[after].$1 == start) return points.sublist(after);
  final (date0, value0) = points[after - 1];
  final (date1, value1) = points[after];
  final share = date0.daysUntil(start) / date0.daysUntil(date1);
  return [
    (start, value0 + (value1 - value0) * share),
    ...points.sublist(after),
  ];
}

/// Whether [tyre] was on the car at some time from [start] (null: ever) to
/// [today].
bool _onIn(CarWork work, TyreSet tyre, LocalDate? start, LocalDate today) =>
    work
        .stintsOf(tyre)
        .any(
          (stint) =>
              !stint.from.isAfter(today) &&
              (start == null || !(stint.to ?? today).isBefore(start)),
        );

/// Each set's km over the period, rising while it's on the car and flat
/// while it's off; a set that wasn't on in the period isn't drawn.
class TyreKmChart extends ConsumerWidget {
  const TyreKmChart({required this.work, required this.period, super.key});

  final CarWork work;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (work.fittings.isEmpty) return ChartMessage(_emptyMessage(work));
    final today = ref.watch(todayProvider);
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final start = period.start(today);
    final lines = [
      for (final tyre in _sets(work))
        if (_onIn(work, tyre, start, today))
          DateLine(
            label: tyre.name,
            points: _from(work.tyreLine(tyre, today), start),
            color: _colorOf(scheme, work, tyre),
          ),
    ].where((line) => line.points.isNotEmpty).toList();
    if (lines.isEmpty) {
      return const ChartMessage('No tyres on the car in this period.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateLineChart(
          lines: lines,
          value: (value, {required axis}) =>
              axis ? formats.axisNumber(value) : formats.km(value),
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [for (final line in lines) (line.color, line.label, false)],
        ),
      ],
    );
  }
}

/// Each month's km of the period as a bar split by the sets that did them
/// (tyres not added here in grey); above it, the period's km.
class KmByTyresChart extends ConsumerWidget {
  const KmByTyresChart({required this.work, required this.period, super.key});

  final CarWork work;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final byMonth = work.sharesByMonth;
    final events = [
      for (final MapEntry(key: month, value: parts) in byMonth.entries)
        (month.firstDay, sumKm([for (final (_, km) in parts) km])),
    ];
    final months = chartMonths(events, period, ref);
    if (months == null) {
      return ChartMessage(
        events.isEmpty
            ? (work.km.isEmpty
                  ? 'Add kilometers to see this chart.'
                  : _emptyMessage(work))
            : 'No km in this period.',
      );
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final formats = ref.watch(formatsProvider);
    final order = _sets(work);
    int rank(TyreSet? tyre) =>
        tyre == null ? order.length : order.indexWhere((t) => t.id == tyre.id);
    Color colorOf(TyreSet? tyre) =>
        tyre == null ? scheme.outline : _colorOf(scheme, work, tyre);
    final (first, last) = months;
    final bars = <(YearMonth, List<(TyreSet?, double)>)>[
      for (var month = first; !month.isAfter(last); month = month.addMonths(1))
        (month, [...?byMonth[month]]..sort((a, b) => rank(a.$1) - rank(b.$1))),
    ];
    final total = sumKm([
      for (final (_, parts) in bars)
        for (final (_, km) in parts) km,
    ]);
    final shown = <int?, TyreSet?>{
      for (final (_, parts) in bars)
        for (final (tyre, km) in parts)
          if (km > 0) tyre?.id: tyre,
    };
    final legend = [...shown.values]..sort((a, b) => rank(a) - rank(b));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PeriodLine(
          period: period,
          first: first,
          figures: [(formats.km(total), null)],
        ),
        _StackedMonthBars(
          bars: bars,
          colorOf: colorOf,
          nameOf: (tyre) => tyre?.name ?? 'Other tyres',
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [
            for (final tyre in legend)
              (colorOf(tyre), tyre?.name ?? 'Other tyres', false),
          ],
        ),
      ],
    );
  }
}

/// One bar a month split into parts, in the style of the app's month bars:
/// values on the left, a few months below, and a touched bar's month and
/// parts.
class _StackedMonthBars extends ConsumerWidget {
  const _StackedMonthBars({
    required this.bars,
    required this.colorOf,
    required this.nameOf,
  });

  /// In month order, each with its parts, bottom first.
  final List<(YearMonth, List<(TyreSet?, double)>)> bars;
  final Color Function(TyreSet? tyre) colorOf;
  final String Function(TyreSet? tyre) nameOf;

  static const _height = 180.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final formats = ref.watch(formatsProvider);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontSize: 11,
    );
    double totalOf(List<(TyreSet?, double)> parts) =>
        sumKm([for (final (_, km) in parts) km]);
    var maxY = bars.fold(0.0, (most, bar) => math.max(most, totalOf(bar.$2)));
    if (maxY == 0) maxY = 1;
    maxY *= 1.08;
    final named = {0, (bars.length - 1) ~/ 2, bars.length - 1};

    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final room = math.max(0.0, constraints.maxWidth - 56);
          final width = (room / bars.length * 0.6).clamp(1.5, 16.0);
          return BarChart(
            BarChartData(
              minY: 0,
              maxY: maxY,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: scheme.outlineVariant, strokeWidth: 0.6),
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
                      child: Text(formats.axisNumber(y), style: small),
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
                  maxContentWidth: 240,
                  getTooltipColor: (_) => scheme.inverseSurface,
                  getTooltipItem: (group, index, rod, _) {
                    final (month, parts) = bars[group.x];
                    return BarTooltipItem(
                      [
                        '${formats.month(month)}: '
                            '${formats.km(totalOf(parts))}',
                        for (final (tyre, km) in parts.reversed)
                          if (km > 0) '${nameOf(tyre)}: ${formats.km(km)}',
                      ].join('\n'),
                      TextStyle(color: scheme.onInverseSurface, fontSize: 12),
                    );
                  },
                ),
              ),
              barGroups: [
                for (final (index, (_, parts)) in bars.indexed)
                  BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: totalOf(parts),
                        width: width,
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(
                          math.min(2, width / 2),
                        ),
                        rodStackItems: [
                          for (final (from, to, color) in _stack(parts))
                            BarChartRodStackItem(from, to, color),
                        ],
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

  /// Each part's span of its bar, bottom first, with its color.
  List<(double, double, Color)> _stack(List<(TyreSet?, double)> parts) {
    var y = 0.0;
    return [
      for (final (tyre, km) in parts)
        if (km > 0) (y, y += km, colorOf(tyre)),
    ];
  }
}

/// Which set was on the car when over the period: a track a set, colored
/// while it was on.
class TyreTimelineChart extends ConsumerWidget {
  const TyreTimelineChart({
    required this.work,
    required this.period,
    super.key,
  });

  final CarWork work;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final stints = [
      for (final stint in work.stints)
        if (!stint.from.isAfter(today)) stint,
    ];
    if (stints.isEmpty) return ChartMessage(_emptyMessage(work));
    final start = period.start(today) ?? stints.first.from;
    final shown = [
      for (final stint in stints)
        if (!(stint.to ?? today).isBefore(start)) stint,
    ];
    if (shown.isEmpty) {
      return const ChartMessage('No tyres on the car in this period.');
    }
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final days = math.max(1, start.daysUntil(today) + 1);
    double at(LocalDate date) =>
        (start.daysUntil(date) / days).clamp(0.0, 1.0).toDouble();
    final sets = [
      for (final tyre in _sets(work))
        if (shown.any((stint) => stint.tyre.id == tyre.id)) tyre,
    ];
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    // Up to four dates below: the start, the end and two between, each
    // once (a period of a few days has fewer).
    final span = days - 1;
    final ticks = {
      for (var i = 0; i < 4; i++) start.addDays((span * i / 3).round()),
    }.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final tyre in sets) ...[
          Text(tyre.name, style: small, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final color = _colorOf(theme.colorScheme, work, tyre);
              return SizedBox(
                height: 12,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    for (final stint in shown)
                      if (stint.tyre.id == tyre.id)
                        Positioned(
                          left: width * at(stint.from),
                          width: math.max(
                            2,
                            width *
                                (at((stint.to ?? today).addDays(1)) -
                                    at(stint.from)),
                          ),
                          top: 0,
                          bottom: 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          height: 16,
          child: Stack(
            children: [
              for (final tick in ticks)
                Align(
                  alignment: Alignment(
                    span == 0 ? -1 : -1 + 2 * start.daysUntil(tick) / span,
                    0,
                  ),
                  child: Text(
                    formats.axisDate(tick, short: days <= 120),
                    style: small?.copyWith(fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
