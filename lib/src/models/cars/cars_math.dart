import 'dart:math' as math;

import '../shared/dated_amounts.dart';
import '../shared/finance_currency.dart';
import '../shared/local_date.dart';
import '../shared/year_month.dart';
import 'car.dart';
import 'car_km.dart';
import 'km.dart';
import 'tyre_fitting.dart';
import 'tyre_set.dart';

/// Kilometers of one car or of several, month by month: each month's
/// entries added up.
class KmSummary {
  KmSummary(Iterable<CarKm> entries) : byMonth = _byMonth(entries);

  static Map<YearMonth, double> _byMonth(Iterable<CarKm> entries) {
    final months = <YearMonth, List<double>>{};
    for (final entry in entries) {
      months.putIfAbsent(entry.month, () => []).add(entry.km);
    }
    final sorted = [...months.keys]..sort();
    return {for (final month in sorted) month: sumKm(months[month]!)};
  }

  /// Each month with an entry and its km, oldest first.
  final Map<YearMonth, double> byMonth;

  bool get isEmpty => byMonth.isEmpty;

  /// Every month's km added up.
  double get total => sumKm(byMonth.values);

  /// The first month with an entry; null without any.
  YearMonth? get first => byMonth.keys.firstOrNull;

  /// The latest month with an entry; null without any.
  YearMonth? get latest => byMonth.keys.lastOrNull;

  /// The km of [latest].
  double get latestKm => byMonth.values.lastOrNull ?? 0;

  /// The km of [year].
  double kmIn(int year) => sumKm([
    for (final MapEntry(key: month, value: km) in byMonth.entries)
      if (month.year == year) km,
  ]);

  /// How many months of [year] have an entry.
  int monthsIn(int year) =>
      byMonth.keys.where((month) => month.year == year).length;

  /// [year]'s km a month on average, over its months with an entry; null
  /// when it has none.
  double? averageIn(int year) {
    final months = monthsIn(year);
    return months == 0 ? null : kmIn(year) / months;
  }

  /// Each month on its 1st with its km, for the charts.
  List<DatedAmount> get events => [
    for (final MapEntry(key: month, value: km) in byMonth.entries)
      (month.firstDay, km),
  ];
}

/// Part of a month's km that a set of tyres (or tyres not known here) did:
/// from [from] to [to], both within the month.
class TyreShare {
  const TyreShare({
    required this.tyre,
    required this.km,
    required this.from,
    required this.to,
  });

  /// Null for tyres not known here (before the car's first fitting).
  final TyreSet? tyre;

  /// More than 0, with one decimal at most.
  final double km;
  final LocalDate from;
  final LocalDate to;

  YearMonth get month => YearMonth.of(from);
}

/// When a set of tyres was on the car: from [from] until the day before
/// the next fitting, or on and on ([to] null).
class TyreStint {
  const TyreStint({required this.tyre, required this.from, required this.to});

  final TyreSet tyre;
  final LocalDate from;

  /// Its last day; null while it's on.
  final LocalDate? to;
}

/// A car with everything it has: its kilometers, its sets of tyres and
/// their fittings. Each month's km go to the sets that were on in it (see
/// [sharesOf]); a set's km are what it had done before plus its shares.
class CarWork {
  CarWork({
    required this.car,
    required Iterable<CarKm> km,
    required Iterable<TyreSet> tyres,
    required Iterable<TyreFitting> fittings,
  }) : km = [...km]..sort(_byMonth),
       tyres = [...tyres]..sort(_byId),
       fittings = [...fittings]..sort(_byDate);

  final Car car;

  /// By month.
  final List<CarKm> km;

  /// In the order they were added.
  final List<TyreSet> tyres;

  /// By date.
  final List<TyreFitting> fittings;

  late final summary = KmSummary(km);

  /// The entry of [month]; null when it has none.
  CarKm? entryOf(YearMonth month) =>
      km.where((entry) => entry.month == month).firstOrNull;

  TyreSet? tyreOf(int id) => tyres.where((tyre) => tyre.id == id).firstOrNull;

  /// The fitting on [date]; null when there's none.
  TyreFitting? fittingOn(LocalDate date) =>
      fittings.where((fitting) => fitting.date == date).firstOrNull;

  /// The set on the car on [date]: the set of the latest fitting on or
  /// before it; null before the first fitting.
  TyreSet? onAt(LocalDate date) {
    TyreFitting? latest;
    for (final fitting in fittings) {
      if (fitting.date.isAfter(date)) break;
      latest = fitting;
    }
    return latest == null ? null : tyreOf(latest.tyreId);
  }

  /// The set on the car before [fitting]: the one it took off.
  TyreSet? before(TyreFitting fitting) => onAt(fitting.date.addDays(-1));

  /// [tyre]'s fittings, by date.
  List<TyreFitting> fittingsOf(TyreSet tyre) => [
    for (final fitting in fittings)
      if (fitting.tyreId == tyre.id) fitting,
  ];

  /// The fittings in [month], by date.
  List<TyreFitting> fittingsIn(YearMonth month) => [
    for (final fitting in fittings)
      if (YearMonth.of(fitting.date) == month) fitting,
  ];

  /// The km [month]'s fittings say the car did before them.
  double kmBeforeIn(YearMonth month) =>
      sumKm([for (final fitting in fittingsIn(month)) fitting.kmBefore]);

  /// [month]'s km split among the sets on in it, in order: each fitting in
  /// it gives the set it took off the km it says the car did before it,
  /// and the set on at the month's end gets the rest of the month's km
  /// (none while the month has no entry, nor below 0). Parts of no km are
  /// left out.
  List<TyreShare> sharesOf(YearMonth month) {
    final first = month.firstDay;
    final last = month.lastDay;
    var tyre = onAt(first.addDays(-1));
    var from = first;
    var used = 0.0;
    final shares = <TyreShare>[];
    for (final fitting in fittingsIn(month)) {
      if (fitting.kmBefore > 0) {
        shares.add(
          TyreShare(
            tyre: tyre,
            km: fitting.kmBefore,
            from: from,
            to: fitting.date.isAfter(from) ? fitting.date.addDays(-1) : from,
          ),
        );
      }
      used = roundKm(used + fitting.kmBefore);
      tyre = tyreOf(fitting.tyreId);
      from = fitting.date;
    }
    final rest = roundKm(math.max(0, (entryOf(month)?.km ?? 0) - used));
    if (rest > 0) {
      shares.add(TyreShare(tyre: tyre, km: rest, from: from, to: last));
    }
    return shares;
  }

  /// Every month's shares, oldest first: the months with an entry or with
  /// a fitting that says km before it.
  late final List<TyreShare> shares = [
    for (final month in {
      ...summary.byMonth.keys,
      for (final fitting in fittings)
        if (fitting.kmBefore > 0) YearMonth.of(fitting.date),
    }.toList()..sort())
      ...sharesOf(month),
  ];

  /// [tyre]'s km: what it had done before, and its share of every month
  /// while it was on.
  double tyreKm(TyreSet tyre) => sumKm([
    tyre.earlierKm,
    for (final share in shares)
      if (share.tyre?.id == tyre.id) share.km,
  ]);

  /// [tyre]'s km since its latest fitting.
  double seasonKm(TyreSet tyre) {
    final since = fittingsOf(tyre).lastOrNull?.date;
    if (since == null) return 0;
    return sumKm([
      for (final share in shares)
        if (share.tyre?.id == tyre.id && !share.from.isBefore(since)) share.km,
    ]);
  }

  /// When each set was on, by date.
  List<TyreStint> get stints => [
    for (final (index, fitting) in fittings.indexed)
      if (tyreOf(fitting.tyreId) case final tyre?)
        TyreStint(
          tyre: tyre,
          from: fitting.date,
          to: index + 1 < fittings.length
              ? fittings[index + 1].date.addDays(-1)
              : null,
        ),
  ];

  /// [tyre]'s stints, by date.
  List<TyreStint> stintsOf(TyreSet tyre) => [
    for (final stint in stints)
      if (stint.tyre.id == tyre.id) stint,
  ];

  /// The current set of each kind: the one fitted first most recently, a
  /// set not fitted yet counting as newer than any fitted one (the newest
  /// added first).
  late final Map<TyreKind, TyreSet> current = {
    for (final kind in TyreKind.values) kind: ?_newest(kind),
  };

  TyreSet? _newest(TyreKind kind) {
    TyreSet? newest;
    for (final tyre in tyres) {
      if (tyre.kind != kind) continue;
      if (newest == null || _isNewer(tyre, newest)) newest = tyre;
    }
    return newest;
  }

  bool _isNewer(TyreSet a, TyreSet b) {
    final firstA = fittingsOf(a).firstOrNull?.date;
    final firstB = fittingsOf(b).firstOrNull?.date;
    if (firstA != firstB) {
      if (firstA == null) return true;
      if (firstB == null) return false;
      return firstA.isAfter(firstB);
    }
    return (a.id ?? 0) > (b.id ?? 0);
  }

  /// Whether [tyre] is its kind's current set.
  bool isCurrent(TyreSet tyre) => current[tyre.kind]?.id == tyre.id;

  /// The sets that aren't current, the latest used first.
  List<TyreSet> get past {
    final sets = [
      for (final tyre in tyres)
        if (!isCurrent(tyre)) tyre,
    ];
    LocalDate? lastUsed(TyreSet tyre) => fittingsOf(tyre).lastOrNull?.date;
    sets.sort((a, b) {
      final lastA = lastUsed(a);
      final lastB = lastUsed(b);
      if (lastA == lastB) return (b.id ?? 0) - (a.id ?? 0);
      if (lastA == null) return 1;
      if (lastB == null) return -1;
      return lastB.compareTo(lastA);
    });
    return sets;
  }

  /// The month a new km entry starts on: the month after the latest one
  /// (this month at most), or last month without any; never before the
  /// month the car was bought.
  YearMonth nextMonth(LocalDate today) {
    final now = YearMonth.of(today);
    final latest = summary.latest;
    var month = latest == null ? now.addMonths(-1) : latest.addMonths(1);
    if (month.isAfter(now)) month = now;
    final bought = YearMonth.of(car.bought);
    return month.isBefore(bought) ? bought : month;
  }

  /// Each month's km by the set (null: not known here) that did them, for
  /// the chart of km per month by tyres.
  Map<YearMonth, List<(TyreSet?, double)>> get sharesByMonth {
    final months = <YearMonth, Map<int?, (TyreSet?, double)>>{};
    for (final share in shares) {
      final month = months.putIfAbsent(share.month, () => {});
      final key = share.tyre?.id;
      final was = month[key]?.$2 ?? 0;
      month[key] = (share.tyre, roundKm(was + share.km));
    }
    return {
      for (final MapEntry(key: month, value: parts) in months.entries)
        month: [...parts.values],
    };
  }

  /// [tyre]'s km over time up to [today]: what it had done before from its
  /// first share, rising through each share and flat between them.
  List<DatedAmount> tyreLine(TyreSet tyre, LocalDate today) {
    final own = [
      for (final share in shares)
        if (share.tyre?.id == tyre.id && !share.from.isAfter(today)) share,
    ];
    final start = fittingsOf(tyre).firstOrNull?.date ?? own.firstOrNull?.from;
    if (start == null || start.isAfter(today)) return const [];
    var total = tyre.earlierKm;
    final points = <DatedAmount>[(start, total)];
    for (final share in own) {
      // Flat while it was off: until the day before this share starts.
      if (share.from.isAfter(points.last.$1.addDays(1))) {
        points.add((share.from, total));
      }
      total = roundKm(total + share.km);
      final end = share.to.isAfter(today) ? today : share.to;
      if (end.isAfter(points.last.$1)) {
        points.add((end, total));
      } else {
        points.last = (points.last.$1, total);
      }
    }
    if (today.isAfter(points.last.$1)) points.add((today, total));
    return points;
  }
}

int _byMonth(CarKm a, CarKm b) {
  final byMonth = a.month.compareTo(b.month);
  return byMonth != 0 ? byMonth : (a.id ?? 0).compareTo(b.id ?? 0);
}

int _byId(TyreSet a, TyreSet b) => (a.id ?? 0).compareTo(b.id ?? 0);

int _byDate(TyreFitting a, TyreFitting b) {
  final byDate = a.date.compareTo(b.date);
  return byDate != 0 ? byDate : (a.id ?? 0).compareTo(b.id ?? 0);
}

/// [cars] with their kilometers, tyres and fittings, in the cars' order.
List<CarWork> carsWork({
  required List<Car> cars,
  required List<CarKm> km,
  required List<TyreSet> tyres,
  required List<TyreFitting> fittings,
}) => [
  for (final car in cars)
    CarWork(
      car: car,
      km: [
        for (final entry in km)
          if (entry.carId == car.id) entry,
      ],
      tyres: [
        for (final tyre in tyres)
          if (tyre.carId == car.id) tyre,
      ],
      fittings: [
        for (final fitting in fittings)
          if (fitting.carId == car.id) fitting,
      ],
    ),
];

/// A calendar year's km, and the months that have an entry in it.
class KmYear {
  const KmYear({required this.year, required this.km, required this.months});

  final int year;
  final double km;
  final int months;

  /// A month on average, over its months with an entry.
  double get average => months == 0 ? 0 : km / months;
}

/// Every year with km in [events] (each month on its 1st), newest first.
List<KmYear> kmYears(List<DatedAmount> events) {
  final km = <int, double>{};
  final months = <int, Set<int>>{};
  for (final (date, amount) in events) {
    km[date.year] = roundKm((km[date.year] ?? 0) + amount);
    months.putIfAbsent(date.year, () => {}).add(date.month);
  }
  final years = [...km.keys]..sort((a, b) => b - a);
  return [
    for (final year in years)
      KmYear(year: year, km: km[year]!, months: months[year]!.length),
  ];
}

/// The overview's totals: every car's cost in the totals' currency, and
/// their kilometers.
class CarsTotals {
  const CarsTotals({
    required this.cars,
    required this.cost,
    required this.km,
    required this.year,
  });

  final int cars;

  /// What every car cost, each at its purchase date's rate when it isn't
  /// in the totals' currency.
  final double cost;

  /// Every car's months together.
  final KmSummary km;

  /// This year.
  final int year;
}

/// Cars' cars with everything they have, and the overview's figures in the
/// totals' [currency]. Costs are converted at each car's own saved rate, so
/// nothing waits for today's rates.
class CarsFigures {
  CarsFigures({
    required this.currency,
    required this.today,
    required this.work,
  });

  /// The totals' currency.
  final FinanceCurrency currency;
  final LocalDate today;

  /// Every car, in the order they were added.
  final List<CarWork> work;

  CarWork? workOf(int carId) {
    for (final car in work) {
      if (car.car.id == carId) return car;
    }
    return null;
  }

  late final totals = CarsTotals(
    cars: work.length,
    cost: work.fold(0, (sum, car) => sum + car.car.costIn(currency)),
    km: KmSummary([for (final car in work) ...car.km]),
    year: today.year,
  );

  /// The car a km entry added on the overview starts on: the car of the
  /// latest entry added, else the first car; null without cars.
  Car? get lastDriven {
    Car? car;
    var latest = -1;
    for (final candidate in work) {
      car ??= candidate.car;
      for (final entry in candidate.km) {
        if ((entry.id ?? 0) > latest) {
          latest = entry.id ?? 0;
          car = candidate.car;
        }
      }
    }
    return car;
  }
}
