import 'dart:math' as math;

import '../shared/fx_rates.dart';
import '../shared/local_date.dart';
import 'holdings.dart';
import 'projection.dart';

/// What a projection grows from: a stock's or the overall's value today,
/// what was invested, and how long that money has been in on average.
class ProjectionBase {
  const ProjectionBase({
    required this.value,
    required this.invested,
    required this.averageDaysHeld,
  });

  /// One stock, in its currency.
  factory ProjectionBase.ofHolding(StockHolding holding, LocalDate today) {
    var weighted = 0.0;
    for (final result in holding.purchases) {
      weighted +=
          result.purchase.amount * result.purchase.date.daysUntil(today);
    }
    return ProjectionBase(
      value: holding.shares == 0 ? 0 : holding.value,
      invested: holding.invested,
      averageDaysHeld: holding.invested == 0
          ? null
          : weighted / holding.invested,
    );
  }

  /// The overall in euros at today's rates (the stocks it counts).
  factory ProjectionBase.ofPortfolio(
    Portfolio portfolio,
    FxRates? rates,
    LocalDate today,
  ) {
    var invested = 0.0;
    var weighted = 0.0;
    for (final holding in portfolio.counted) {
      for (final result in holding.purchases) {
        final amount =
            toEuro(result.purchase.amount, holding.stock.currency, rates) ?? 0;
        invested += amount;
        weighted += amount * result.purchase.date.daysUntil(today);
      }
    }
    return ProjectionBase(
      value: portfolio.value,
      invested: portfolio.invested,
      averageDaysHeld: invested == 0 ? null : weighted / invested,
    );
  }

  /// Today's value; null when there are shares but no price yet.
  final double? value;
  final double invested;

  /// Today − the amount-weighted average purchase date, in days; null
  /// without purchases.
  final double? averageDaysHeld;

  /// (value − invested) ÷ invested; null without purchases or a price.
  double? get totalReturn {
    final value = this.value;
    return value == null || invested <= 0
        ? null
        : (value - invested) / invested;
  }

  /// The total return spread over the average holding time, as a yearly
  /// rate: (1 + total return)^(365.25 ÷ days held) − 1. Null without
  /// purchases or before a day has passed.
  double? get holdingTimeRate {
    final total = totalReturn;
    final days = averageDaysHeld;
    if (total == null || days == null || days <= 0 || 1 + total <= 0) {
      return null;
    }
    return math.pow(1 + total, 365.25 / days) - 1;
  }

  /// The yearly rate [method] grows by (with [fixedRate] for a fixed one).
  double? rateFor(GrowthMethod method, {double? fixedRate}) => switch (method) {
    GrowthMethod.holdingTime => holdingTimeRate,
    GrowthMethod.totalReturn => totalReturn,
    GrowthMethod.fixedRate => fixedRate,
  };
}

/// Where a projection gets to, or why it can't be worked out.
class ProjectionOutcome {
  const ProjectionOutcome._({this.rate, this.value, this.problem});

  const ProjectionOutcome.unavailable(String problem)
    : this._(problem: problem);

  /// The yearly rate it grows by.
  final double? rate;

  /// The value on the target date.
  final double? value;
  final String? problem;
}

/// The 1st of every month from the month after [today] that comes before
/// [target]: when the monthly contributions are added.
List<LocalDate> contributionDates(LocalDate today, LocalDate target) {
  final dates = <LocalDate>[];
  var month = DateTime.utc(today.year, today.month + 1);
  while (true) {
    final date = LocalDate(month.year, month.month, 1);
    if (!date.isBefore(target)) return dates;
    dates.add(date);
    month = DateTime.utc(month.year, month.month + 1);
  }
}

/// The value on [at] (from [today] to [target]): [start] grown at the
/// yearly [rate], plus each monthly contribution made by then, grown from
/// its date. Growth compounds by days: (1 + rate)^(days ÷ 365.25).
double projectedValue({
  required double start,
  required double rate,
  required double monthly,
  required LocalDate today,
  required LocalDate target,
  required LocalDate at,
}) {
  double grow(double amount, LocalDate from) =>
      amount * math.pow(1 + rate, from.daysUntil(at) / 365.25);
  var value = grow(start, today);
  if (monthly > 0) {
    for (final date in contributionDates(today, target)) {
      if (date.isAfter(at)) break;
      value += grow(monthly, date);
    }
  }
  return value;
}

/// Works out [projection] from [base] as of [today].
ProjectionOutcome project(
  Projection projection,
  ProjectionBase base,
  LocalDate today,
) {
  if (!projection.targetDate.isAfter(today)) {
    return const ProjectionOutcome.unavailable('Its date has passed');
  }
  final start = base.value;
  if (start == null) {
    return const ProjectionOutcome.unavailable('No price yet');
  }
  final rate = base.rateFor(projection.method, fixedRate: projection.fixedRate);
  if (rate == null) {
    return ProjectionOutcome.unavailable(switch (projection.method) {
      GrowthMethod.fixedRate => 'No rate',
      _ when base.invested <= 0 => 'Needs purchases',
      _ => 'Needs a day of history',
    });
  }
  return ProjectionOutcome._(
    rate: rate,
    value: projectedValue(
      start: start,
      rate: rate,
      monthly: projection.monthly,
      today: today,
      target: projection.targetDate,
      at: projection.targetDate,
    ),
  );
}

/// [projection]'s value month by month: today, the 1st of every month
/// after it, and the target date. Empty when it can't be worked out.
List<(LocalDate, double)> projectionCurve(
  Projection projection,
  ProjectionBase base,
  LocalDate today,
) {
  final outcome = project(projection, base, today);
  final rate = outcome.rate;
  final start = base.value;
  if (rate == null || start == null) return const [];
  final target = projection.targetDate;
  final dates = [today, ...contributionDates(today, target), target];
  return [
    for (final date in dates)
      (
        date,
        projectedValue(
          start: start,
          rate: rate,
          monthly: projection.monthly,
          today: today,
          target: target,
          at: date,
        ),
      ),
  ];
}
