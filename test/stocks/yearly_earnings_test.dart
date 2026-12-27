import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/fx_rates.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/stocks/holdings.dart';
import 'package:just_utilities/src/models/stocks/price_history.dart';
import 'package:just_utilities/src/models/stocks/purchase.dart';
import 'package:just_utilities/src/models/stocks/quote.dart';
import 'package:just_utilities/src/models/stocks/split.dart';
import 'package:just_utilities/src/models/stocks/stock.dart';
import 'package:just_utilities/src/models/stocks/yearly_earnings.dart';
import 'package:just_utilities/src/utils/ids.dart';

import '../support/sheet_data.dart';

const vuaa = Stock(
  id: 1,
  symbol: 'VUAA.DE',
  name: 'Vanguard S&P 500 UCITS ETF USD Accumulation',
  exchange: 'XETRA',
  currency: 'EUR',
);

final today = LocalDate.parse('2026-11-28');

Quote quote(String symbol, double price, {String currency = 'EUR'}) => Quote(
  symbol: symbol,
  currency: currency,
  price: price,
  previousClose: null,
  marketTime: DateTime.utc(2026, 11, 27, 16, 36),
  fetchedAt: DateTime.utc(2026, 11, 28, 9),
);

/// Xetra's last trading day of 2025 was 30 Dec, at 112.79.
final history = PriceHistory(
  symbol: 'VUAA.DE',
  currency: 'EUR',
  from: LocalDate.parse('2025-06-23'),
  closes: {
    LocalDate.parse('2025-06-30'): 100.71,
    LocalDate.parse('2025-12-30'): 112.79,
    LocalDate.parse('2026-01-02'): 111.98,
  },
);

void main() {
  final holding = StockHolding.of(
    stock: vuaa,
    purchases: sheetPurchases(1),
    quote: quote('VUAA.DE', 128.98),
  );

  test("the sheet's years: 2025 at its last close, 2026 so far", () {
    final years = holdingYears(holding, history, today)!;

    expect(years.map((y) => y.year), [2025, 2026]);
    final [first, second] = [for (final year in years) year.earnings];
    expect(first.earned, closeTo(82.5516452923, 1e-8));
    expect(years[0].complete, isTrue);
    expect(second.earned, closeTo(679.9429421647, 1e-8));
    expect(years[1].complete, isFalse);
    // VUAA's own return: 2025 from the first buy (100 € for 0.98775187
    // shares), 2026 from 2025's last close.
    expect(first.growth, closeTo(112.79 / (100 / 0.98775187) - 1, 1e-12));
    expect(second.growth, closeTo(128.98 / 112.79 - 1, 1e-12));
    expect(
      first.earned + second.earned,
      closeTo(holding.profit!, 1e-8),
      reason: 'the years add up to the profit',
    );
  });

  test('how each year comes about: its values, the money added, and the '
      'money invested on average, which its % is of', () {
    final years = holdingYears(holding, history, today)!;
    final [first, second] = [for (final year in years) year.earnings];

    // 2025 starts at the first buy: 185 days to 31 Dec.
    expect(years[0].firstBuy, LocalDate.parse('2025-06-30'));
    expect(first.startValue, 0);
    expect(first.added, closeTo(2498.26, 1e-8));
    expect(first.endValue, closeTo(2580.8116452923, 1e-8));
    expect(first.averageInvested, closeTo(1067.3365945946, 1e-8));
    expect(first.earnedFraction, closeTo(0.0773435912, 1e-9));

    // 2026 starts where 2025 ended: 332 days to 28 Nov.
    expect(years[1].firstBuy, isNull);
    expect(second.startValue, closeTo(first.endValue, 1e-8));
    expect(second.added, closeTo(5694.31, 1e-8));
    expect(second.endValue, closeTo(holding.value!, 1e-8));
    expect(second.averageInvested, closeTo(5154.9983922803, 1e-8));
    expect(second.earnedFraction, closeTo(0.1318997389, 1e-9));
  });

  test('a purchase added later moves its year and the next', () {
    final later = StockHolding.of(
      stock: vuaa,
      purchases: [
        ...sheetPurchases(1),
        Purchase(
          uuid: newUuid(),
          stockId: 1,
          date: LocalDate.parse('2025-12-30'),
          amount: 112.79,
          shares: 1,
        ),
      ],
      quote: quote('VUAA.DE', 128.98),
    );

    final years = holdingYears(later, history, today)!;

    // Bought at the year-end close: 2025 doesn't earn more; 2026 gains its
    // rise to today's price. Money added doesn't move VUAA's own return,
    // only the money invested on average (in 2025 for its last 2 days).
    final [first, second] = [for (final year in years) year.earnings];
    expect(first.earned, closeTo(82.5516452923, 1e-8));
    expect(second.earned, closeTo(679.9429421647 + 128.98 - 112.79, 1e-8));
    expect(first.growth, closeTo(112.79 / (100 / 0.98775187) - 1, 1e-12));
    expect(second.growth, closeTo(128.98 / 112.79 - 1, 1e-12));
    expect(first.averageInvested, closeTo(1068.5559459459, 1e-8));
    expect(second.averageInvested, closeTo(5267.7883922803, 1e-8));
  });

  test('splits count from both sides: shares up, earlier closes down', () {
    final split = Split(
      date: LocalDate.parse('2026-06-01'),
      numerator: 2,
      denominator: 1,
    );
    final halved = PriceHistory(
      symbol: 'VUAA.DE',
      currency: 'EUR',
      from: history.from,
      closes: {for (final entry in history.closes) entry.key: entry.value / 2},
    );
    final splitHolding = StockHolding.of(
      stock: vuaa,
      purchases: sheetPurchases(1)
          .where((p) => p.date.isBefore(split.date))
          .toList(),
      quote: quote('VUAA.DE', 128.98 / 2),
      splits: [split],
    );
    final plain = StockHolding.of(
      stock: vuaa,
      purchases: sheetPurchases(1)
          .where((p) => p.date.isBefore(split.date))
          .toList(),
      quote: quote('VUAA.DE', 128.98),
    );

    final withSplit = holdingYears(splitHolding, halved, today)!;
    final withoutSplit = holdingYears(plain, history, today)!;

    for (final (index, year) in withoutSplit.indexed) {
      final expected = year.earnings;
      final earnings = withSplit[index].earnings;
      expect(earnings.earned, closeTo(expected.earned, 1e-8));
      expect(earnings.growth, closeTo(expected.growth!, 1e-12));
      expect(earnings.averageInvested, closeTo(expected.averageInvested, 1e-8));
    }
  });

  test("a year end the history doesn't reach can't be worked out", () {
    final short = PriceHistory(
      symbol: 'VUAA.DE',
      currency: 'EUR',
      from: LocalDate.parse('2026-01-02'),
      closes: {LocalDate.parse('2026-01-02'): 111.98},
    );

    expect(holdingYears(holding, short, today), isNull);
    expect(
      holdingYears(
        StockHolding.of(stock: vuaa, purchases: const []),
        null,
        today,
      ),
      isEmpty,
    );
  });

  test("the overall converts each stock's years at today's rate", () {
    final aapl = vuaa.copyWith(id: 2, symbol: 'AAPL', currency: 'USD');
    final apple = StockHolding.of(
      stock: aapl,
      purchases: [
        Purchase(
          uuid: newUuid(),
          stockId: 2,
          date: LocalDate.parse('2026-03-02'),
          amount: 1000,
          shares: 5,
        ),
      ],
      quote: quote('AAPL', 220, currency: 'USD'),
    );
    final rates = FxRates(
      date: LocalDate.parse('2026-11-27'),
      perEuro: const {'USD': 1.1},
      fetchedAt: DateTime.utc(2026, 11, 28),
    );
    final portfolio = Portfolio.of([holding, apple], rates);

    final years = portfolioYears(portfolio, {'VUAA.DE': history}, rates, today);

    expect(years.map((y) => y.year), [2025, 2026]);
    final [first, second] = [for (final year in years) year.earnings];
    expect(first.earned, closeTo(82.5516452923, 1e-8));
    expect(second.earned, closeTo(679.9429421647 + 100 / 1.1, 1e-8));
    expect(first.earned + second.earned, closeTo(portfolio.profit, 1e-8));
    // 2025 only had VUAA.
    expect(first.growth, closeTo(112.79 / (100 / 0.98775187) - 1, 1e-12));
    expect(second.growth, isNotNull);
    // Apple's $1,000 is in it from 2 Mar: 272 of the 332 days.
    expect(
      second.averageInvested,
      closeTo(5154.9983922803 + 1000 / 1.1 * 272 / 332, 1e-8),
    );
  });
}
