import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/cars/car.dart';
import 'package:just_utilities/src/models/cars/car_km.dart';
import 'package:just_utilities/src/models/cars/cars_math.dart';
import 'package:just_utilities/src/models/cars/tyre_fitting.dart';
import 'package:just_utilities/src/models/cars/tyre_set.dart';
import 'package:just_utilities/src/models/shared/ecb_conversion.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/shared/year_month.dart';

LocalDate d(String date) => LocalDate.parse(date);

YearMonth m(String month) => YearMonth.parse(month);

/// Bought 15 Mar 2026 for 289,000 kr (25,287.50 €).
final volvo = Car(
  id: 1,
  uuid: 'c1',
  name: 'Volvo V60',
  plate: 'KJL 47P',
  bought: d('2026-03-15'),
  cost: 289000,
  currency: FinanceCurrency.sek,
  conversion: EcbConversion(
    amount: 25287.5,
    rate: 0.0875,
    date: d('2026-03-13'),
  ),
);

/// Bought 2 Sep 2021 for 12,500 € (127,500 kr).
final toyota = Car(
  id: 2,
  uuid: 'c2',
  name: 'Toyota Yaris',
  plate: 'DFT 803',
  bought: d('2021-09-02'),
  cost: 12500,
  currency: FinanceCurrency.eur,
  conversion: EcbConversion(amount: 127500, rate: 10.2, date: d('2021-09-02')),
);

const volvoMonths = <String, double>{
  '2026-03': 600,
  '2026-04': 1300,
  '2026-05': 1400,
  '2026-06': 1600,
  '2026-07': 1900,
  '2026-08': 1200,
  '2026-09': 1200,
  '2026-10': 1400,
  '2026-11': 1500,
};

List<CarKm> kmOf(int carId, Map<String, double> months, {int firstId = 1}) => [
  for (final (index, MapEntry(key: month, value: km)) in months.entries.indexed)
    CarKm(
      id: firstId + index,
      uuid: 'k${firstId + index}',
      carId: carId,
      month: m(month),
      km: km,
    ),
];

const winter = TyreSet(
  id: 1,
  uuid: 't1',
  carId: 1,
  kind: TyreKind.winter,
  name: 'Nokian Hakkapeliitta R5',
  dimension: '205/55 R16',
  earlierKm: 8000,
);

const summer = TyreSet(
  id: 2,
  uuid: 't2',
  carId: 1,
  kind: TyreKind.summer,
  name: 'Michelin Primacy 4',
  dimension: '205/55 R16',
);

TyreFitting fit(int id, int tyreId, String date, {double kmBefore = 0}) =>
    TyreFitting(
      id: id,
      uuid: 'f$id',
      carId: 1,
      tyreId: tyreId,
      date: d(date),
      kmBefore: kmBefore,
    );

/// Winter tyres from the day it was bought, summer ones from 15 Apr (the
/// winter ones having done 500 km of April), winter again from 28 Oct (the
/// summer ones having done 1,000 km of October).
final volvoFittings = [
  fit(1, 1, '2026-03-15'),
  fit(2, 2, '2026-04-15', kmBefore: 500),
  fit(3, 1, '2026-10-28', kmBefore: 1000),
];

CarWork volvoWork({
  List<CarKm>? km,
  List<TyreSet>? tyres,
  List<TyreFitting>? fittings,
}) => CarWork(
  car: volvo,
  km: km ?? kmOf(1, volvoMonths),
  tyres: tyres ?? [winter, summer],
  fittings: fittings ?? volvoFittings,
);

/// [km] as these tests write it: 600, 940.5.
String km(double km) => km == km.roundToDouble() ? '${km.toInt()}' : '$km';

String shares(CarWork work, String month) => [
  for (final share in work.sharesOf(m(month)))
    '${share.tyre?.name ?? 'none'} ${km(share.km)} '
        '${share.from.day}-${share.to.day}',
].join(', ');

void main() {
  test("a month's km go to the tyres on in it: a fitting gives the set it "
      'takes off the km it says, and the set put on the rest', () {
    final work = volvoWork();
    expect(shares(work, '2026-03'), 'Nokian Hakkapeliitta R5 600 15-31');
    expect(
      shares(work, '2026-04'),
      'Nokian Hakkapeliitta R5 500 1-14, Michelin Primacy 4 800 15-30',
    );
    expect(shares(work, '2026-07'), 'Michelin Primacy 4 1900 1-31');
    expect(
      shares(work, '2026-10'),
      'Michelin Primacy 4 1000 1-27, Nokian Hakkapeliitta R5 400 28-31',
    );
    expect(shares(work, '2026-11'), 'Nokian Hakkapeliitta R5 1500 1-30');

    expect(work.tyreKm(winter), 8000 + 600 + 500 + 400 + 1500);
    expect(work.tyreKm(summer), 800 + 7300 + 1000);
    expect(work.seasonKm(winter), 400 + 1500);
    expect(work.seasonKm(summer), 800 + 7300 + 1000);
    // Every km went to a set.
    expect(work.shares.fold(0.0, (sum, share) => sum + share.km), 12100);
  });

  test('km with a decimal are shared out and added up exactly', () {
    final work = volvoWork(
      km: kmOf(1, {...volvoMonths, '2026-10': 1390, '2026-11': 1500.4}),
      fittings: [
        fit(1, 1, '2026-03-15'),
        fit(2, 2, '2026-04-15', kmBefore: 500.3),
        fit(3, 1, '2026-10-28', kmBefore: 940.2),
      ],
    );
    // In doubles 1390 − 940.2 is 449.79999999999995, and the winter tyres'
    // km add up to 11050.499999999998: rounded, they're what was typed.
    expect(
      shares(work, '2026-04'),
      'Nokian Hakkapeliitta R5 500.3 1-14, Michelin Primacy 4 799.7 15-30',
    );
    expect(
      shares(work, '2026-10'),
      'Michelin Primacy 4 940.2 1-27, Nokian Hakkapeliitta R5 449.8 28-31',
    );
    expect(work.kmBeforeIn(m('2026-10')), 940.2);
    expect(work.tyreKm(winter), 11050.5);
    expect(work.seasonKm(winter), 1950.2);
    expect(work.tyreKm(summer), 9039.9);
    expect(work.sharesByMonth[m('2026-10')], [
      (summer, 940.2),
      (winter, 449.8),
    ]);
    expect(work.summary.total, 12090.4);
    expect(work.summary.kmIn(2026), 12090.4);
    expect(work.summary.latestKm, 1500.4);
    expect(work.tyreLine(winter, d('2026-11-28')).last.$2, 11050.5);

    // 0.1 + 0.7 is 0.7999999999999999 in doubles: a month of 0.8 km whose
    // fittings say 0.1 and 0.7 km before them leaves the set put on last
    // nothing, not a sliver.
    final sliver = volvoWork(
      km: kmOf(1, {'2026-03': 600, '2026-04': 0.8}),
      fittings: [
        fit(1, 1, '2026-03-15'),
        fit(2, 2, '2026-04-10', kmBefore: 0.1),
        fit(3, 1, '2026-04-20', kmBefore: 0.7),
      ],
    );
    expect(
      shares(sliver, '2026-04'),
      'Nokian Hakkapeliitta R5 0.1 1-9, Michelin Primacy 4 0.7 10-19',
    );
    expect(sliver.kmBeforeIn(m('2026-04')), 0.8);
  });

  test('which set is on when, and what each fitting took off', () {
    final work = volvoWork();
    expect(work.onAt(d('2026-03-14')), isNull);
    expect(work.onAt(d('2026-03-15')), winter);
    expect(work.onAt(d('2026-04-14')), winter);
    expect(work.onAt(d('2026-04-15')), summer);
    expect(work.onAt(d('2026-11-28')), winter);
    expect(work.before(volvoFittings[0]), isNull);
    expect(work.before(volvoFittings[1]), winter);
    expect(work.before(volvoFittings[2]), summer);
    expect(
      [
        for (final stint in work.stints)
          '${stint.tyre.id}: ${stint.from}–${stint.to}',
      ],
      [
        '1: 2026-03-15–2026-04-14',
        '2: 2026-04-15–2026-10-27',
        '1: 2026-10-28–null',
      ],
    );
    expect(work.kmBeforeIn(m('2026-10')), 1000);
    expect(work.fittingOn(d('2026-04-15'))?.id, 2);
  });

  test("before a car's first fitting its km go to no set; a fitting on "
      "a month's 1st says nothing before it", () {
    final work = volvoWork(
      fittings: [
        fit(1, 2, '2026-05-01'),
        fit(2, 1, '2026-10-20', kmBefore: 900),
      ],
    );
    expect(shares(work, '2026-04'), 'none 1300 1-30');
    expect(shares(work, '2026-05'), 'Michelin Primacy 4 1400 1-31');
    expect(work.tyreKm(summer), 1400 + 1600 + 1900 + 1200 + 1200 + 900);
    expect(work.tyreKm(winter), 8000 + 500 + 1500);
  });

  test("a fitting's km before count while its month has no km yet, and a "
      "month's km below them leave the set put on nothing", () {
    final noOctober = volvoWork(
      km: kmOf(1, {...volvoMonths}..remove('2026-10')),
    );
    expect(shares(noOctober, '2026-10'), 'Michelin Primacy 4 1000 1-27');
    expect(noOctober.tyreKm(summer), 800 + 7300 + 1000);
    expect(noOctober.tyreKm(winter), 8000 + 600 + 500 + 1500);

    final tooFew = volvoWork(km: kmOf(1, {...volvoMonths, '2026-10': 700}));
    expect(shares(tooFew, '2026-10'), 'Michelin Primacy 4 1000 1-27');
  });

  test('the current set of a kind is the one fitted first most recently; '
      'one not fitted yet is newer, an older one added later is past', () {
    const primacy5 = TyreSet(
      id: 3,
      uuid: 't3',
      carId: 1,
      kind: TyreKind.summer,
      name: 'Michelin Primacy 5',
      dimension: '205/55 R16',
    );
    const old = TyreSet(
      id: 4,
      uuid: 't4',
      carId: 1,
      kind: TyreKind.summer,
      name: 'Old summer tyres',
      dimension: '205/55 R16',
    );
    var work = volvoWork();
    expect(work.current, {TyreKind.winter: winter, TyreKind.summer: summer});
    expect(work.past, isEmpty);

    // Fitted before the Primacy 4 were first: it's past.
    work = volvoWork(
      tyres: [winter, summer, old],
      fittings: [...volvoFittings, fit(4, 4, '2026-03-20', kmBefore: 100)],
    );
    expect(work.current[TyreKind.summer], summer);
    expect(work.past, [old]);

    // New summer tyres in storage replace the Primacy 4.
    work = volvoWork(tyres: [winter, summer, primacy5]);
    expect(work.current[TyreKind.summer], primacy5);
    expect(work.isCurrent(summer), isFalse);
    expect(work.past, [summer]);
    expect(work.current.containsKey(TyreKind.allYear), isFalse);
  });

  test("a set's km over time rise while it's on and stay flat while it's "
      'off, from what it had done before', () {
    final work = volvoWork();
    expect(
      [
        for (final (date, km) in work.tyreLine(winter, d('2026-11-28')))
          '$date $km',
      ],
      [
        '2026-03-15 8000.0',
        '2026-03-31 8600.0',
        '2026-04-14 9100.0',
        '2026-10-28 9100.0',
        '2026-10-31 9500.0',
        '2026-11-28 11000.0',
      ],
    );
    expect(work.tyreLine(summer, d('2026-11-28')).first, (d('2026-04-15'), 0));
    expect(work.tyreLine(summer, d('2026-11-28')).last, (
      d('2026-11-28'),
      9100,
    ));
  });

  test('km month by month: totals, years and a month on average', () {
    final summary = KmSummary([
      ...kmOf(1, volvoMonths),
      ...kmOf(2, {'2026-10': 400, '2026-11': 350, '2025-12': 300}, firstId: 20),
    ]);
    expect(summary.total, 12100 + 1050);
    expect(summary.first, m('2025-12'));
    expect(summary.latest, m('2026-11'));
    expect(summary.latestKm, 1850);
    expect(summary.kmIn(2026), 12850);
    expect(summary.monthsIn(2026), 9);
    expect(summary.averageIn(2026), closeTo(1427.8, 0.1));
    expect(summary.averageIn(2024), isNull);

    final years = kmYears(summary.events);
    expect(
      [for (final year in years) (year.year, year.km, year.months)],
      [(2026, 12850.0, 9), (2025, 300.0, 1)],
    );
  });

  test('a new month starts after the latest one, at most this month, and '
      'never before the car was bought', () {
    final today = d('2026-11-28');
    expect(volvoWork().nextMonth(today), m('2026-11'));
    expect(
      volvoWork(km: kmOf(1, {'2026-09': 1200})).nextMonth(today),
      m('2026-10'),
    );
    expect(volvoWork(km: const []).nextMonth(today), m('2026-10'));
    expect(volvoWork(km: const []).nextMonth(d('2026-03-20')), m('2026-03'));
  });

  test("the totals: every car's cost in the totals' currency, each at its "
      "purchase date's rate, and their km", () {
    final work = [
      volvoWork(),
      CarWork(
        car: toyota,
        km: kmOf(2, {'2026-10': 400, '2026-11': 350}, firstId: 20),
        tyres: const [],
        fittings: const [],
      ),
    ];
    final sek = CarsFigures(
      currency: FinanceCurrency.sek,
      today: d('2026-11-28'),
      work: work,
    );
    expect(sek.totals.cars, 2);
    expect(sek.totals.cost, 289000 + 127500);
    expect(sek.totals.km.kmIn(2026), 12850);
    expect(sek.totals.km.latestKm, 1850);
    final eur = CarsFigures(
      currency: FinanceCurrency.eur,
      today: d('2026-11-28'),
      work: work,
    );
    expect(eur.totals.cost, 25287.5 + 12500);
    // The car of the latest month added.
    expect(sek.lastDriven, toyota);
    expect(sek.workOf(1)?.car, volvo);
  });

  test("each month's km by the sets that did them, for the chart", () {
    final work = volvoWork();
    final april = work.sharesByMonth[m('2026-04')]!;
    expect(
      [for (final (tyre, km) in april) (tyre?.id, km)],
      [(1, 500), (2, 800)],
    );
    expect(work.sharesByMonth.length, 9);
  });
}
