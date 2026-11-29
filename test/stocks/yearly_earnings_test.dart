import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/core/ids.dart';
import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/utilities/stocks/domain/fx_rates.dart';
import 'package:just_utilities/src/utilities/stocks/domain/holdings.dart';
import 'package:just_utilities/src/utilities/stocks/domain/price_history.dart';
import 'package:just_utilities/src/utilities/stocks/domain/purchase.dart';
import 'package:just_utilities/src/utilities/stocks/domain/quote.dart';
import 'package:just_utilities/src/utilities/stocks/domain/split.dart';
import 'package:just_utilities/src/utilities/stocks/domain/stock.dart';
import 'package:just_utilities/src/utilities/stocks/domain/yearly_earnings.dart';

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
    expect(years[0].earned, closeTo(82.5516452923, 1e-8));
    expect(years[0].complete, isTrue);
    expect(years[1].earned, closeTo(679.9429421647, 1e-8));
    expect(years[1].complete, isFalse);
    // VUAA's own return: 2025 from the first buy (100 € for 0.98775187
    // shares), 2026 from 2025's last close.
    expect(years[0].growth, closeTo(112.79 / (100 / 0.98775187) - 1, 1e-12));
    expect(years[1].growth, closeTo(128.98 / 112.79 - 1, 1e-12));
    expect(
      years[0].earned + years[1].earned,
      closeTo(holding.profit!, 1e-8),
      reason: 'the years add up to the profit',
    );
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

    // Bought at the year-end close: 2025 doesn't change; 2026 gains its
    // rise to today's price. Money added doesn't move the returns.
    expect(years[0].earned, closeTo(82.5516452923, 1e-8));
    expect(years[1].earned, closeTo(679.9429421647 + 128.98 - 112.79, 1e-8));
    expect(years[0].growth, closeTo(112.79 / (100 / 0.98775187) - 1, 1e-12));
    expect(years[1].growth, closeTo(128.98 / 112.79 - 1, 1e-12));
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

    expect(withSplit[0].earned, closeTo(withoutSplit[0].earned, 1e-8));
    expect(withSplit[1].earned, closeTo(withoutSplit[1].earned, 1e-8));
    expect(withSplit[0].growth, closeTo(withoutSplit[0].growth!, 1e-12));
    expect(withSplit[1].growth, closeTo(withoutSplit[1].growth!, 1e-12));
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
    expect(years[0].earned, closeTo(82.5516452923, 1e-8));
    expect(years[1].earned, closeTo(679.9429421647 + 100 / 1.1, 1e-8));
    expect(years[0].earned + years[1].earned, closeTo(portfolio.profit, 1e-8));
    // 2025 only had VUAA.
    expect(years[0].growth, closeTo(112.79 / (100 / 0.98775187) - 1, 1e-12));
    expect(years[1].growth, isNotNull);
  });
}
