import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/fx_rates.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/stocks/earnings.dart';
import 'package:just_utilities/src/models/stocks/holdings.dart';
import 'package:just_utilities/src/models/stocks/price_history.dart';
import 'package:just_utilities/src/models/stocks/purchase.dart';
import 'package:just_utilities/src/models/stocks/quote.dart';
import 'package:just_utilities/src/models/stocks/stock.dart';
import 'package:just_utilities/src/utils/ids.dart';

final today = LocalDate.parse('2026-03-02');

Quote quote(String symbol, double price, String currency) => Quote(
  symbol: symbol,
  currency: currency,
  price: price,
  previousClose: null,
  marketTime: DateTime.utc(2026, 3, 2, 16),
  fetchedAt: DateTime.utc(2026, 3, 2, 17),
);

Purchase buy(int stockId, String date, double amount, double shares) =>
    Purchase(
      uuid: newUuid(),
      stockId: stockId,
      date: LocalDate.parse(date),
      amount: amount,
      shares: shares,
    );

/// A in euros: 10 shares at 10 on 5 Jan; it closed at 12 on 30 Jan and is
/// at 15 today.
final a = StockHolding.of(
  stock: const Stock(
    id: 1,
    symbol: 'AAA.DE',
    name: 'A',
    exchange: 'XETRA',
    currency: 'EUR',
  ),
  purchases: [buy(1, '2026-01-05', 100, 10)],
  quote: quote('AAA.DE', 15, 'EUR'),
);

/// B in dollars: 1 share at $110 on 2 Feb; $132 today.
final b = StockHolding.of(
  stock: const Stock(
    id: 2,
    symbol: 'BBB',
    name: 'B',
    exchange: 'NYSE',
    currency: 'USD',
  ),
  purchases: [buy(2, '2026-02-02', 110, 1)],
  quote: quote('BBB', 132, 'USD'),
);

final histories = {
  'AAA.DE': PriceHistory(
    symbol: 'AAA.DE',
    currency: 'EUR',
    from: LocalDate.parse('2025-12-29'),
    closes: {
      LocalDate.parse('2026-01-05'): 10,
      LocalDate.parse('2026-01-30'): 12,
    },
  ),
};

/// $1.10 to the euro.
final rates = FxRates(
  date: LocalDate.parse('2026-02-27'),
  perEuro: const {'USD': 1.1},
  fetchedAt: DateTime.utc(2026, 3, 2),
);

Earnings? overall({LocalDate? from, LocalDate? to}) => earningsBetween(
  holdings: [a, b],
  histories: histories,
  from: from,
  to: to ?? today,
  today: today,
  rates: rates,
  inEuro: true,
);

void main() {
  test('two stocks: what they earned in euros, and their return chained '
      'between the purchases', () {
    final earnings = overall(from: LocalDate.parse('2026-01-01'))!;

    // A: 150 − 100; B: $132 − $110 = $22 = €20.
    expect(earnings.earned, closeTo(70, 1e-9));
    expect(earnings.startValue, 0);
    expect(earnings.added, closeTo(200, 1e-9));
    expect(earnings.endValue, closeTo(270, 1e-9));
    // A alone from 10 to 12 (its close before B's purchase), then both:
    // 120 + €100 grow to 150 + €120.
    expect(earnings.growth, closeTo(1.2 * 270 / 220 - 1, 1e-12));
  });

  test('a stock held before the period starts at its last close before it', () {
    final earnings = overall(from: LocalDate.parse('2026-02-01'))!;

    // A from 10 × 12 = 120 to 150; B as before.
    expect(earnings.earned, closeTo(30 + 20, 1e-9));
    expect(earnings.startValue, closeTo(120, 1e-9));
    expect(earnings.added, closeTo(100, 1e-9));
    expect(earnings.growth, closeTo(270 / 220 - 1, 1e-12));
  });

  test('the money invested on average counts each purchase from its day on, '
      'and what was held before all along', () {
    // Nothing held on 1 Jan: from A's purchase on 5 Jan to 2 Mar is 57
    // days, B's €100 in it for the last 29 of them.
    final year = overall(from: LocalDate.parse('2026-01-01'))!;
    expect(year.averageInvested, closeTo(100 + 100 * 29 / 57, 1e-9));
    expect(year.earnedFraction, closeTo(70 / (100 + 100 * 29 / 57), 1e-12));

    // The same days, whether asked for from 1 Jan or from the first buy.
    expect(overall()!.averageInvested, closeTo(year.averageInvested, 1e-9));

    // A's 120 for all 30 days from 1 Feb, B's €100 for 29 of them.
    final since = overall(from: LocalDate.parse('2026-02-01'))!;
    expect(since.averageInvested, closeTo(120 + 100 * 29 / 30, 1e-9));
    expect(since.earnedFraction, closeTo(50 / (120 + 100 * 29 / 30), 1e-12));
  });

  test('money added on the last day counts for that day only, unless it is '
      'all there is', () {
    Earnings from(String day, List<Purchase> purchases) => earningsBetween(
      holdings: [
        StockHolding.of(stock: a.stock, purchases: purchases, quote: a.quote),
      ],
      histories: histories,
      from: LocalDate.parse(day),
      to: today,
      today: today,
    )!;

    // 10 shares at 12 on 31 Jan; 30 days, the 150 in it on the last one.
    final added = from('2026-02-01', [
      buy(1, '2026-01-05', 100, 10),
      buy(1, '2026-03-02', 150, 10),
    ]);
    expect(added.averageInvested, closeTo(120 + 150 / 30, 1e-9));

    final first = from('2026-02-01', [buy(1, '2026-03-02', 100, 10)]);
    expect(first.averageInvested, closeTo(100, 1e-9));
    expect(first.earnedFraction, closeTo(0.5, 1e-12));
  });

  test("money that lost has a negative %, though the stock's own return is "
      'positive', () {
    // 1 share worth 100 on 1 Jan, 10 more bought at 200 on 1 Feb, 150 now.
    final late = StockHolding.of(
      stock: a.stock,
      purchases: [buy(1, '2025-12-01', 90, 1), buy(1, '2026-02-01', 2000, 10)],
      quote: quote('AAA.DE', 150, 'EUR'),
    );

    final earnings = earningsBetween(
      holdings: [late],
      histories: {
        'AAA.DE': PriceHistory(
          symbol: 'AAA.DE',
          currency: 'EUR',
          from: LocalDate.parse('2025-11-24'),
          closes: {LocalDate.parse('2025-12-30'): 100},
        ),
      },
      from: LocalDate.parse('2026-01-01'),
      to: today,
      today: today,
    )!;

    expect(earnings.earned, closeTo(11 * 150 - 100 - 2000, 1e-9));
    expect(earnings.growth, closeTo(0.5, 1e-12));
    // 61 days from 1 Jan, the 2,000 in it for the last 30.
    expect(
      earnings.earnedFraction,
      closeTo(-450 / (100 + 2000 * 30 / 61), 1e-12),
    );
  });

  test("one stock's return is its price change, whatever else was bought", () {
    final more = StockHolding.of(
      stock: a.stock,
      purchases: [buy(1, '2026-01-05', 100, 10), buy(1, '2026-02-10', 70, 5)],
      quote: a.quote,
    );

    final all = earningsBetween(
      holdings: [more],
      histories: histories,
      from: null,
      to: today,
      today: today,
    )!;

    expect(all.earned, closeTo(15 * 15 - 170, 1e-9));
    expect(all.growth, closeTo(15 / 10 - 1, 1e-12));
  });

  test('a missing price gives nothing; nothing held gives no return', () {
    // B has no closes, so its value at the end of February isn't known.
    expect(overall(to: LocalDate.parse('2026-02-28')), isNull);
    // A has no close before 2026, when it was held.
    expect(
      earningsBetween(
        holdings: [a],
        histories: const {},
        from: LocalDate.parse('2026-02-01'),
        to: today,
        today: today,
      ),
      isNull,
    );

    final before = overall(
      from: LocalDate.parse('2025-01-01'),
      to: LocalDate.parse('2025-12-31'),
    )!;
    expect(before.earned, 0);
    expect(before.averageInvested, 0);
    expect(before.earnedFraction, isNull);
    expect(before.growth, isNull);
  });
}
