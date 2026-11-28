import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/core/ids.dart';
import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/utilities/stocks/domain/holdings.dart';
import 'package:just_utilities/src/utilities/stocks/domain/projection.dart';
import 'package:just_utilities/src/utilities/stocks/domain/projection_math.dart';
import 'package:just_utilities/src/utilities/stocks/domain/quote.dart';
import 'package:just_utilities/src/utilities/stocks/domain/stock.dart';

import '../support/sheet_data.dart';

const vuaa = Stock(
  id: 1,
  symbol: 'VUAA.DE',
  name: 'Vanguard S&P 500 UCITS ETF USD Accumulation',
  exchange: 'XETRA',
  currency: 'EUR',
);

final today = LocalDate.parse('2026-11-28');
final target = LocalDate.parse('2040-09-01');

StockHolding sheetAt(double price) => StockHolding.of(
  stock: vuaa,
  purchases: sheetPurchases(1),
  quote: Quote(
    symbol: 'VUAA.DE',
    currency: 'EUR',
    price: price,
    previousClose: null,
    marketTime: DateTime.utc(2026, 11, 27, 16, 36),
    fetchedAt: DateTime.utc(2026, 11, 28, 9),
  ),
);

Projection projection(
  GrowthMethod method, {
  double? rate,
  double monthly = 0,
}) => Projection(
  uuid: newUuid(),
  name: 'Projected 50',
  targetDate: target,
  method: method,
  fixedRate: rate,
  monthly: monthly,
);

void main() {
  final base = ProjectionBase.ofHolding(sheetAt(128.98), today);

  test("the sheet's base: today's value, its return, the money's average "
      'age', () {
    expect(base.value, closeTo(8955.064587457, 1e-6));
    expect(base.totalReturn, closeTo(0.0930714766, 1e-9));
    expect(base.averageDaysHeld, closeTo(228.6604838, 1e-6));
    expect(base.holdingTimeRate, closeTo(0.1527500262, 1e-9));
  });

  test("the sheet's three methods, from today's value to 1 Sep 2040", () {
    expect(
      project(projection(GrowthMethod.holdingTime), base, today).value,
      closeTo(63324.43194, 1e-4),
    );
    expect(
      project(projection(GrowthMethod.totalReturn), base, today).value,
      closeTo(30471.22131, 1e-4),
    );
    final fixed = project(
      projection(GrowthMethod.fixedRate, rate: 0.08),
      base,
      today,
    );
    expect(fixed.value, closeTo(25822.25940, 1e-4));
    expect(fixed.rate, 0.08);
  });

  test('monthly contributions count from next month until the target', () {
    final dates = contributionDates(today, target);

    expect(dates, hasLength(165));
    expect(dates.first, LocalDate.parse('2026-12-01'));
    expect(dates.last, LocalDate.parse('2040-08-01'));
    expect(
      contributionDates(today, LocalDate.parse('2040-09-15')).last,
      LocalDate.parse('2040-09-01'),
    );
    expect(
      project(
        projection(GrowthMethod.fixedRate, rate: 0.08, monthly: 500),
        base,
        today,
      ).value,
      closeTo(172982.09001, 1e-3),
    );
  });

  test('the curve starts at today and ends at the target value', () {
    final curve = projectionCurve(
      projection(GrowthMethod.fixedRate, rate: 0.08, monthly: 500),
      base,
      today,
    );

    expect(curve.first.$1, today);
    expect(curve.first.$2, closeTo(8955.064587457, 1e-6));
    expect(curve.last.$1, target);
    expect(curve.last.$2, closeTo(172982.09001, 1e-3));
    expect(curve, hasLength(167));
  });

  test('what a projection needs', () {
    final empty = ProjectionBase.ofHolding(
      StockHolding.of(stock: vuaa, purchases: const []),
      today,
    );

    expect(
      project(projection(GrowthMethod.totalReturn), empty, today).problem,
      'Needs purchases',
    );
    expect(
      project(
        projection(GrowthMethod.fixedRate, rate: 0.05, monthly: 100),
        empty,
        today,
      ).value,
      greaterThan(165 * 100),
    );
    expect(
      project(
        Projection(
          uuid: newUuid(),
          name: 'Past',
          targetDate: today,
          method: GrowthMethod.fixedRate,
          fixedRate: 0.08,
        ),
        base,
        today,
      ).problem,
      'Its date has passed',
    );
    final boughtToday = ProjectionBase.ofHolding(
      StockHolding.of(
        stock: vuaa,
        purchases: sheetPurchases(1)
            .take(1)
            .map((p) => p.copyWith(date: today)),
        quote: sheetAt(110).quote,
      ),
      today,
    );
    expect(boughtToday.holdingTimeRate, isNull);
    expect(
      project(projection(GrowthMethod.holdingTime), boughtToday, today).problem,
      'Needs a day of history',
    );
  });

  test('projections survive a round trip through JSON', () {
    final saved = projection(
      GrowthMethod.fixedRate,
      rate: 0.08,
      monthly: 500,
    ).copyWithId(7);

    expect(Projection.fromJson(7, saved.toJson()), saved);
  });
}

extension on Projection {
  Projection copyWithId(int id) => Projection(
    id: id,
    uuid: uuid,
    name: name,
    stockId: stockId,
    targetDate: targetDate,
    method: method,
    fixedRate: fixedRate,
    monthly: monthly,
  );
}
