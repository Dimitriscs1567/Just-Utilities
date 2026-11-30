import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/repositories/stocks/stocks_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_yahoo.dart';
import '../support/stocks_seed.dart';
import '../support/test_app.dart';

Finder amountField() => find.widgetWithText(TextFormField, 'Amount (€)');
Finder sharesField() => find.widgetWithText(TextFormField, 'Shares');

void main() {
  testWidgets('an empty overview invites you to add a stock', (tester) async {
    await pumpApp(tester, location: '/stocks');

    expect(find.text('Add your first stock'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Add stock'));
    await tester.pumpAndSettle();
    expect(find.text('Name or ticker, e.g. VUAA or Apple'), findsOneWidget);
  });

  testWidgets('search shows the prices of stocks, ETFs and funds, and a tap '
      'adds one', (tester) async {
    final yahoo = FakeYahoo(
      prices: {'VUAA.L': 141.06, 'VUAA.DE': 128.98, 'VUAA.MI': 128.92},
      currencies: {'VUAA.L': 'USD'},
      matches: [
        searchResult('VUAA.L', exchange: 'London'),
        searchResult('VUAA.DE'),
        searchResult('^GSPC', kind: 'INDEX', name: 'S&P 500'),
        searchResult('VUAA.MI', exchange: 'Milan'),
      ],
    );
    final app = await pumpApp(
      tester,
      yahoo: yahoo.client,
      location: '/stocks/add',
    );

    await tester.enterText(find.byType(TextField), 'VUAA');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    expect(find.text('VUAA.DE'), findsOneWidget);
    expect(find.text('€128.98'), findsOneWidget);
    expect(find.text(r'$141.06'), findsOneWidget);
    expect(find.text('^GSPC'), findsNothing);

    await tester.tap(find.text('VUAA.DE'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'VUAA'), findsOneWidget);
    expect(find.textContaining('€128.98', findRichText: true), findsOneWidget);
    final stocks = await tester.runAsync(
      () => StocksRepository(app.database).stocks(),
    );
    expect(stocks!.single.symbol, 'VUAA.DE');
    expect(stocks.single.currency, 'EUR');
    expect(stocks.single.exchange, 'XETRA');

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Stocks'), findsOneWidget);
    expect(find.text('VUAA'), findsOneWidget);
  });

  testWidgets('a stock already added shows as Added', (tester) async {
    final yahoo = FakeYahoo(
      prices: {'VUAA.DE': 129.28},
      matches: [searchResult('VUAA.DE')],
    );
    await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedVuaa(),
      location: '/stocks/add',
      tall: true,
    );

    await tester.enterText(find.byType(TextField), 'VUAA');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    expect(find.text('Added'), findsOneWidget);

    await tester.tap(find.text('VUAA.DE'));
    await tester.pumpAndSettle();
    expect(find.text('Purchases · 18'), findsOneWidget);
  });

  testWidgets('the overview shows the overall and each stock, and refreshes '
      'on demand', (tester) async {
    final yahoo = FakeYahoo(prices: {'VUAA.DE': 129.28});
    await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedVuaa(),
      location: '/stocks',
    );

    expect(yahoo.chartRequests, 1, reason: 'the refresh at start');
    // The stock's card has its current price after its ticker.
    expect(find.text('VUAA'), findsOneWidget);
    expect(find.text('€129.28'), findsOneWidget);
    expect(find.text('€8,975.89'), findsNWidgets(2));
    expect(find.text('+€783.32 · +9.56%'), findsOneWidget);
    expect(
      find.textContaining('Invested €8,192.57 · ', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('+0.78% today', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('Prices updated today'), findsOneWidget);

    await tester.tap(find.byTooltip('Refresh prices'));
    await tester.pumpAndSettle();
    expect(yahoo.chartRequests, 2);
  });

  testWidgets('a failed update shows a banner and keeps the last prices', (
    tester,
  ) async {
    await pumpApp(
      tester,
      yahoo: FakeYahoo().client,
      seed: seedVuaa(),
      location: '/stocks',
    );

    expect(
      find.textContaining(
        "Couldn't update VUAA.DE: No data found, symbol may be delisted. "
        'Prices from today',
      ),
      findsOneWidget,
    );
    expect(find.text('€8,975.89'), findsNWidgets(2));
  });

  testWidgets('a purchase is saved with its calculated price', (tester) async {
    final app = await pumpApp(
      tester,
      yahoo: FakeYahoo(prices: {'VUAA.DE': 129.28}).client,
      seed: seedVuaa(purchases: false),
      location: '/stocks/1',
      tall: true,
    );
    expect(
      find.text('No purchases yet. Add each purchase as your broker shows it.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Add purchase'));
    await tester.pumpAndSettle();
    expect(find.text('New VUAA purchase'), findsOneWidget);
    await tester.enterText(amountField(), '530,92');
    await tester.enterText(sharesField(), '4.19981805');
    await tester.pump();
    expect(
      find.text('Price per share: €126.42 (amount ÷ shares)'),
      findsOneWidget,
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Purchases · 1'), findsOneWidget);
    expect(find.text('€530.92 · 4.19981805 at €126.42'), findsOneWidget);
    final purchases = await tester.runAsync(
      () => StocksRepository(app.database).purchases(),
    );
    expect(purchases!.single.amount, 530.92);
    expect(purchases.single.shares, 4.19981805);
    expect(purchases.single.date, testToday);
  });

  testWidgets('the form refuses empty, zero and unreadable numbers', (
    tester,
  ) async {
    await pumpApp(
      tester,
      yahoo: FakeYahoo(prices: {'VUAA.DE': 129.28}).client,
      seed: seedVuaa(purchases: false),
      location: '/stocks/1/purchases/new',
    );

    await tester.enterText(sharesField(), '0');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the amount'), findsOneWidget);
    expect(find.text('Enter a number above zero'), findsOneWidget);

    await tester.enterText(amountField(), '1,2,3.4.5');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a number, like 530.92'), findsOneWidget);
  });

  testWidgets('a purchase is edited and deleted from its menu', (tester) async {
    await pumpApp(
      tester,
      yahoo: FakeYahoo(prices: {'VUAA.DE': 129.28}).client,
      seed: seedVuaa(),
      location: '/stocks/1',
      tall: true,
    );
    expect(find.text('Purchases · 18'), findsOneWidget);

    await tester.tap(find.byTooltip('Purchase options').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit').last);
    await tester.pumpAndSettle();
    expect(find.text('Edit VUAA purchase'), findsOneWidget);
    expect(find.text('530.92'), findsOneWidget);
    expect(find.text('4.19981805'), findsOneWidget);
    await tester.enterText(amountField(), '540');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('€540.00 · 4.19981805 at'), findsOneWidget);

    await tester.tap(find.byTooltip('Purchase options').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this purchase?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Purchases · 17'), findsOneWidget);
  });

  testWidgets('leaving a changed form asks first', (tester) async {
    final app = await pumpApp(
      tester,
      yahoo: FakeYahoo(prices: {'VUAA.DE': 129.28}).client,
      seed: seedVuaa(purchases: false),
      location: '/stocks/1/purchases/new',
    );

    await tester.enterText(amountField(), '100');
    // enterText doesn't pump, and the form only stops leaving once it
    // rebuilds with the change.
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('New VUAA purchase'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'VUAA'), findsOneWidget);
    final purchases = await tester.runAsync(
      () => StocksRepository(app.database).purchases(),
    );
    expect(purchases, isEmpty);
  });

  testWidgets('deleting a stock asks, then removes it with its purchases', (
    tester,
  ) async {
    final app = await pumpApp(
      tester,
      yahoo: FakeYahoo(prices: {'VUAA.DE': 129.28}).client,
      seed: seedVuaa(),
      location: '/stocks/1',
      tall: true,
    );

    await tester.tap(find.byTooltip('Stock options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete stock'));
    await tester.pumpAndSettle();
    expect(find.text('Delete VUAA?'), findsOneWidget);
    expect(find.text('Its 18 purchases are deleted too.'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Add your first stock'), findsOneWidget);
    final (stocks, purchases) = (await tester.runAsync(() async {
      final repository = StocksRepository(app.database);
      return (await repository.stocks(), await repository.purchases());
    }))!;
    expect(stocks, isEmpty);
    expect(purchases, isEmpty);
  });

  testWidgets('a stock that is not there says so', (tester) async {
    await pumpApp(tester, location: '/stocks/42');

    expect(find.text("This stock isn't here"), findsOneWidget);
    await tester.tap(find.text('Back to Stocks'));
    await tester.pumpAndSettle();
    expect(find.text('Add your first stock'), findsOneWidget);
  });
}
