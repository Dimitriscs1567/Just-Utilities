import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/core/ids.dart';
import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/utilities/stocks/domain/fx_rates.dart';
import 'package:just_utilities/src/utilities/stocks/domain/holdings.dart';
import 'package:just_utilities/src/utilities/stocks/domain/purchase.dart';
import 'package:just_utilities/src/utilities/stocks/domain/quote.dart';
import 'package:just_utilities/src/utilities/stocks/domain/split.dart';
import 'package:just_utilities/src/utilities/stocks/domain/stock.dart';

import '../support/sheet_data.dart';

const vuaa = Stock(
  id: 1,
  symbol: 'VUAA.DE',
  name: 'Vanguard S&P 500 UCITS ETF USD Accumulation',
  exchange: 'XETRA',
  currency: 'EUR',
);

Quote quote(
  String symbol,
  double price, {
  double? previousClose,
  String currency = 'EUR',
}) => Quote(
  symbol: symbol,
  currency: currency,
  price: price,
  previousClose: previousClose,
  marketTime: DateTime.utc(2026, 11, 27, 16, 36),
  fetchedAt: DateTime.utc(2026, 11, 28, 9),
);

void main() {
  group('the sheet', () {
    final holding = StockHolding.of(
      stock: vuaa,
      purchases: sheetPurchases(1),
      quote: quote('VUAA.DE', 129.28),
    );

    test('adds up the shares and the amounts', () {
      expect(holding.shares, closeTo(69.42986965, 1e-9));
      expect(holding.invested, closeTo(8192.57, 1e-9));
    });

    test('values the holding at the current price', () {
      expect(holding.value, closeTo(8975.893548352, 1e-6));
      expect(holding.profit, closeTo(783.323548352, 1e-6));
      expect(holding.profitFraction, closeTo(0.0956138975, 1e-10));
    });

    test("gives each purchase's profit like the sheet's Profit column", () {
      final last = holding.purchases.last;

      expect(last.purchase.date, LocalDate.parse('2026-11-25'));
      expect(last.buyPrice, closeTo(126.415000288, 1e-8));
      expect(last.value, closeTo(542.952477504, 1e-8));
      expect(last.profit, closeTo(12.032477504, 1e-8));
      expect(last.profitFraction, closeTo(0.0226634474, 1e-10));
    });

    test('moves with the latest session', () {
      final moved = StockHolding.of(
        stock: vuaa,
        purchases: sheetPurchases(1),
        quote: quote('VUAA.DE', 128.98, previousClose: 127.66),
      );

      expect(moved.dayChange, closeTo(91.647427938, 1e-8));
      expect(moved.dayChangeFraction, closeTo(0.0103399655, 1e-10));
    });
  });

  test('keeps purchases in date order', () {
    final holding = StockHolding.of(
      stock: vuaa,
      purchases: sheetPurchases(1).reversed,
    );

    expect(
      holding.purchases.map((p) => p.purchase.date.toString()).first,
      '2025-06-30',
    );
  });

  test('without a price there is no value yet, but the amounts add up', () {
    final holding = StockHolding.of(stock: vuaa, purchases: sheetPurchases(1));

    expect(holding.invested, closeTo(8192.57, 1e-9));
    expect(holding.value, isNull);
    expect(holding.profit, isNull);
    expect(holding.purchases.first.profitFraction, isNull);
  });

  group('splits', () {
    final nvda = vuaa.copyWith(id: 2, symbol: 'NVDA', currency: 'USD');
    final split = Split(
      date: LocalDate.parse('2024-06-10'),
      numerator: 10,
      denominator: 1,
    );
    Purchase bought(String date, double amount, double shares) => Purchase(
      uuid: newUuid(),
      stockId: 2,
      date: LocalDate.parse(date),
      amount: amount,
      shares: shares,
    );

    test('multiply the shares of purchases made before them', () {
      final before = bought('2024-06-07', 1210, 1);
      final onTheDay = bought('2024-06-10', 1218, 10);
      final holding = StockHolding.of(
        stock: nvda,
        purchases: [before, onTheDay],
        quote: quote('NVDA', 150, currency: 'USD'),
        splits: [split],
      );

      expect(holding.purchases[0].shares, 10);
      expect(holding.purchases[0].buyPrice, 121);
      expect(holding.purchases[1].shares, 10);
      expect(holding.shares, 20);
      expect(holding.value, 3000);
      expect(holding.invested, 2428);
    });

    test('reverse splits divide them', () {
      final reverse = Split(
        date: LocalDate.parse('2025-01-02'),
        numerator: 1,
        denominator: 10,
      );

      expect(adjustedShares(bought('2024-12-30', 100, 50), [reverse]), 5);
      expect(adjustedShares(bought('2024-12-30', 100, 50), [split]), 50);
    });
  });

  group('the overall in euros', () {
    final aapl = vuaa.copyWith(id: 3, symbol: 'AAPL', currency: 'USD');
    final barc = vuaa.copyWith(id: 4, symbol: 'BARC.L', currency: 'GBP');
    final rates = FxRates(
      date: LocalDate.parse('2026-11-27'),
      perEuro: const {'USD': 1.1},
      fetchedAt: DateTime.utc(2026, 11, 28),
    );
    Purchase bought(int stockId, double amount, double shares) => Purchase(
      uuid: newUuid(),
      stockId: stockId,
      date: LocalDate.parse('2026-01-05'),
      amount: amount,
      shares: shares,
    );

    test('converts invested and value at today\'s rate', () {
      final portfolio = Portfolio.of([
        StockHolding.of(
          stock: vuaa,
          purchases: sheetPurchases(1),
          quote: quote('VUAA.DE', 129.28, previousClose: 128),
        ),
        StockHolding.of(
          stock: aapl,
          purchases: [bought(3, 1000, 5)],
          quote: quote('AAPL', 220, previousClose: 200, currency: 'USD'),
        ),
      ], rates);

      expect(portfolio.invested, closeTo(8192.57 + 1000 / 1.1, 1e-6));
      expect(portfolio.value, closeTo(8975.893548352 + 1100 / 1.1, 1e-6));
      expect(portfolio.profit, closeTo(783.323548352 + 100 / 1.1, 1e-6));
      expect(
        portfolio.dayChange,
        closeTo(69.42986965 * 1.28 + 5 * 20 / 1.1, 1e-6),
      );
      expect(portfolio.missing, isEmpty);
    });

    test('leaves out holdings without a price or a rate', () {
      final noPrice = StockHolding.of(
        stock: aapl,
        purchases: [bought(3, 1000, 5)],
      );
      final noRate = StockHolding.of(
        stock: barc,
        purchases: [bought(4, 500, 100)],
        quote: quote('BARC.L', 5.5, currency: 'GBP'),
      );
      final noShares = StockHolding.of(
        stock: aapl.copyWith(id: 5, symbol: 'MSFT'),
        purchases: const [],
      );
      final vuaaHolding = StockHolding.of(
        stock: vuaa,
        purchases: sheetPurchases(1),
        quote: quote('VUAA.DE', 129.28),
      );

      final portfolio = Portfolio.of([
        vuaaHolding,
        noPrice,
        noRate,
        noShares,
      ], rates);

      expect(portfolio.counted, [vuaaHolding]);
      expect(portfolio.missing, [noPrice, noRate]);
      expect(portfolio.invested, closeTo(8192.57, 1e-9));
      expect(portfolio.dayChange, isNull);
    });

    test('euros need no rates at all', () {
      final portfolio = Portfolio.of([
        StockHolding.of(
          stock: vuaa,
          purchases: sheetPurchases(1),
          quote: quote('VUAA.DE', 129.28),
        ),
      ], null);

      expect(portfolio.value, closeTo(8975.893548352, 1e-6));
      expect(portfolio.profitFraction, closeTo(0.0956138975, 1e-10));
    });
  });
}
