import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/core/ids.dart';
import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/utilities/stocks/domain/earnings.dart';
import 'package:just_utilities/src/utilities/stocks/domain/fx_rates.dart';
import 'package:just_utilities/src/utilities/stocks/domain/holdings.dart';
import 'package:just_utilities/src/utilities/stocks/domain/price_history.dart';
import 'package:just_utilities/src/utilities/stocks/domain/purchase.dart';
import 'package:just_utilities/src/utilities/stocks/domain/quote.dart';
import 'package:just_utilities/src/utilities/stocks/domain/stock.dart';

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
    // A alone from 10 to 12 (its close before B's purchase), then both:
    // 120 + €100 grow to 150 + €120.
    expect(earnings.growth, closeTo(1.2 * 270 / 220 - 1, 1e-12));
  });

  test('a stock held before the period starts at its last close before it', () {
    final earnings = overall(from: LocalDate.parse('2026-02-01'))!;

    // A from 10 × 12 = 120 to 150; B as before.
    expect(earnings.earned, closeTo(30 + 20, 1e-9));
    expect(earnings.growth, closeTo(270 / 220 - 1, 1e-12));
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
    expect(before.growth, isNull);
  });
}
