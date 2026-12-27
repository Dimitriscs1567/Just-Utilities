import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/chart_period.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/stocks/chart_spec.dart';
import 'package:just_utilities/src/models/stocks/projection.dart';
import 'package:just_utilities/src/models/stocks/purchase.dart';
import 'package:just_utilities/src/models/stocks/stock.dart';
import 'package:just_utilities/src/providers/shared/router_provider.dart';
import 'package:just_utilities/src/repositories/stocks/stocks_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/utils/ids.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_yahoo.dart';
import '../support/sheet_data.dart';
import '../support/stocks_seed.dart';
import '../support/test_app.dart';

final yahoo = FakeYahoo(prices: {'VUAA.DE': 129.28});

Finder field(String label) => find.widgetWithText(TextFormField, label);

/// VUAA as [seedVuaa] stores it, with [kinds] on the overview.
Future<void> Function(AppDatabase) vuaaWithOverview(
  List<ChartKind> kinds, {
  ChartPeriod period = ChartPeriod.all,
}) => (db) async {
  await seedVuaa()(db);
  await seedCharts(db, const ChartScope.overview(), kinds, period: period);
};

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the overview starts without charts or projections: their Add '
      'buttons stand in their place', (tester) async {
    await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedVuaa(),
      location: '/stocks',
      tall: true,
    );

    expect(find.widgetWithText(OutlinedButton, 'Add chart'), findsOneWidget);
    expect(
      find.widgetWithText(OutlinedButton, 'Add projection'),
      findsOneWidget,
    );
    expect(find.text('Charts'), findsNothing);
    expect(find.text('Projections'), findsNothing);
  });

  testWidgets('Add chart adds the picked chart; yearly earnings show under '
      "each year's amount its % of the money invested on average", (
    tester,
  ) async {
    final app = await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedVuaa(),
      location: '/stocks',
      tall: true,
    );

    await tapAndSettle(tester, find.text('Add chart'));
    expect(find.text('Price with your buys'), findsNothing);
    await tapAndSettle(tester, find.text('Yearly earnings'));

    expect(find.text('Charts'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Add chart'), findsNothing);
    expect(
      find.widgetWithText(OutlinedButton, 'Add projection'),
      findsOneWidget,
    );
    expect(find.text('2025'), findsOneWidget);
    expect(find.text('+€82.55'), findsOneWidget);
    // Of €1,067.34.
    expect(find.text('+7.73%'), findsOneWidget);
    expect(find.text('2026 so far'), findsOneWidget);
    expect(find.text('+€700.77'), findsOneWidget);
    // Of €5,155.00.
    expect(find.text('+13.59%'), findsOneWidget);
    final charts = await tester.runAsync(
      () =>
          StocksRepository(app.database)
              .watchCharts(const ChartScope.overview())
              .first,
    );
    expect(
      [for (final chart in charts!) chart.kind],
      [ChartKind.yearlyEarnings],
    );
  });

  testWidgets('a year opens with how its figures come about, and closes '
      'again', (tester) async {
    await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: vuaaWithOverview([ChartKind.yearlyEarnings]),
      location: '/stocks',
      tall: true,
    );
    // Every year starts closed.
    expect(find.text('Invested on average'), findsNothing);
    expect(
      tester.getSemantics(find.text('2025')),
      isSemantics(
        isButton: true,
        hasTapAction: true,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );

    await tapAndSettle(tester, find.text('2025'));
    expect(
      tester.getSemantics(find.text('2025')),
      isSemantics(hasExpandedState: true, isExpanded: true),
    );
    // Its first year: from the first buy, not 1 January.
    expect(find.text('First buy'), findsOneWidget);
    expect(find.text('30 Jun'), findsOneWidget);
    expect(find.text('Worth on 1 Jan'), findsNothing);
    expect(find.text('€2,498.26'), findsOneWidget);
    expect(find.text('Worth on 31 Dec'), findsOneWidget);
    expect(find.text('€2,580.81'), findsOneWidget);
    expect(find.text('€1,067.34'), findsOneWidget);
    // VUAA from the first buy (100 € for 0.98775187) to 2025's last close.
    expect(find.text('VUAA itself'), findsOneWidget);
    expect(find.text('+11.41%'), findsOneWidget);

    // Both can be open; 2026 starts where 2025 ended.
    await tapAndSettle(tester, find.text('2026 so far'));
    expect(find.text('Worth on 1 Jan'), findsOneWidget);
    expect(find.text('€2,580.81'), findsNWidgets(2));
    expect(find.text('Money added'), findsNWidgets(2));
    expect(find.text('€5,694.31'), findsOneWidget);
    expect(find.text('Worth now'), findsOneWidget);
    expect(find.text('Invested on average'), findsNWidgets(2));
    expect(find.text('€5,155.00'), findsOneWidget);
    // VUAA from 112.79 to 129.28.
    expect(find.text('+14.62%'), findsOneWidget);

    await tapAndSettle(tester, find.text('2025'));
    expect(find.text('First buy'), findsNothing);
    expect(find.text('Worth on 1 Jan'), findsOneWidget);
  });

  testWidgets('with several stocks the overview calls their own return theirs, '
      "a stock's page the stock's", (tester) async {
    await pumpApp(
      tester,
      yahoo: FakeYahoo(prices: {'VUAA.DE': 129.28, 'SAP.DE': 220}).client,
      seed: (db) async {
        await seedVuaa()(db);
        final repository = StocksRepository(db);
        final sap = await repository.addStock(
          const Stock(
            symbol: 'SAP.DE',
            name: 'SAP SE',
            exchange: 'XETRA',
            currency: 'EUR',
          ),
        );
        await repository.addPurchase(
          Purchase(
            uuid: newUuid(),
            stockId: sap.id!,
            date: LocalDate.parse('2026-03-02'),
            amount: 1000,
            shares: 5,
          ),
        );
        for (final scope in [
          const ChartScope.overview(),
          ChartScope.stock(sap.id!),
        ]) {
          await seedCharts(db, scope, [ChartKind.yearlyEarnings]);
        }
      },
      location: '/stocks',
      tall: true,
    );

    await tapAndSettle(tester, find.text('2026 so far'));
    expect(find.text('Your stocks themselves'), findsOneWidget);
    expect(find.text('€6,694.31'), findsOneWidget);

    appContainer(tester).read(routerProvider).go('/stocks/2');
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('2026 so far'));
    // One purchase, all in it from its day on: 10% either way.
    expect(find.text('SAP itself'), findsOneWidget);
    expect(find.text('2 Mar'), findsOneWidget);
    expect(find.text('+10.00%'), findsAtLeast(2));
  });

  testWidgets('Profit % over time says what the period earned and its % of '
      "the money invested on average, over the whole time the total's", (
    tester,
  ) async {
    await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: vuaaWithOverview([
        ChartKind.profitOverTime,
      ], period: ChartPeriod.ytd),
      location: '/stocks',
      tall: true,
    );

    // As "2026 so far" in the yearly earnings.
    expect(
      find.text('This year  +€700.77 · +13.59%', findRichText: true),
      findsOneWidget,
    );

    await tapAndSettle(tester, find.byTooltip('Period of Profit % over time'));
    await tapAndSettle(tester, find.text('All').last);
    // The whole profit and its % of everything put in, as "Now" says.
    expect(
      find.text('Since your first buy  +€783.32 · +9.56%', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Now +9.56%'), findsOneWidget);
  });

  testWidgets('charts with purchases but no prices yet say that the prices '
      'are missing', (tester) async {
    await pumpApp(
      tester,
      yahoo: FakeYahoo(prices: {}).client,
      seed: (db) async {
        final repository = StocksRepository(db);
        final stock = await repository.addStock(vuaa);
        for (final purchase in sheetPurchases(stock.id!)) {
          await repository.addPurchase(purchase);
        }
        await seedCharts(db, const ChartScope.overview(), [
          ChartKind.valueVsInvested,
          ChartKind.yearlyEarnings,
        ]);
        await seedCharts(db, ChartScope.stock(stock.id!), [
          ChartKind.profitPerBuy,
        ]);
      },
      location: '/stocks',
      tall: true,
    );

    expect(find.text('No prices yet.'), findsNWidgets(2));
    expect(find.text('Add purchases to see this chart.'), findsNothing);

    appContainer(tester).read(routerProvider).go('/stocks/1');
    await tester.pumpAndSettle();
    expect(find.text('No prices yet.'), findsOneWidget);
  });

  testWidgets('Edit removes, adds and reorders the charts, and keeps them', (
    tester,
  ) async {
    final app = await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: vuaaWithOverview([
        ChartKind.valueVsInvested,
        ChartKind.yearlyEarnings,
      ]),
      location: '/stocks',
      tall: true,
    );

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove Value vs invested'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add chart'));
    await tester.pumpAndSettle();
    expect(find.text('Price with your buys'), findsNothing);
    await tester.tap(find.text('Allocation'));
    await tester.pumpAndSettle();

    final handle = find.byIcon(Icons.drag_indicator).last;
    final drag = await tester.startGesture(tester.getCenter(handle));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await drag.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    final charts = await tester.runAsync(
      () =>
          StocksRepository(app.database)
              .watchCharts(const ChartScope.overview())
              .first,
    );
    expect(
      [for (final chart in charts!) chart.kind],
      [ChartKind.allocation, ChartKind.yearlyEarnings],
    );
    expect(find.text('Value vs invested'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Allocation')).dy,
      lessThan(tester.getTopLeft(find.text('Yearly earnings')).dy),
    );
  });

  testWidgets('removing the last chart brings back Add chart', (tester) async {
    await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: vuaaWithOverview([ChartKind.allocation]),
      location: '/stocks',
      tall: true,
    );

    await tapAndSettle(tester, find.text('Edit'));
    await tapAndSettle(tester, find.byTooltip('Remove Allocation'));

    expect(find.text('Charts'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Add chart'), findsOneWidget);
  });

  testWidgets("a chart's period is kept", (tester) async {
    final app = await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: vuaaWithOverview([ChartKind.valueVsInvested]),
      location: '/stocks',
      tall: true,
    );

    await tester.tap(find.byTooltip('Period of Value vs invested'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1Y').last);
    await tester.pumpAndSettle();

    expect(find.text('1Y'), findsOneWidget);
    final charts = await tester.runAsync(
      () =>
          StocksRepository(app.database)
              .watchCharts(const ChartScope.overview())
              .first,
    );
    expect(charts!.first.kind, ChartKind.valueVsInvested);
    expect(charts.first.period, ChartPeriod.year1);
  });

  testWidgets('a projection is added on the overview and shows where it gets '
      'to', (tester) async {
    final app = await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedVuaa(),
      location: '/stocks',
      tall: true,
    );

    await tapAndSettle(tester, find.text('Add projection'));
    expect(find.text('New projection'), findsOneWidget);
    expect(find.text('15.7% a year now'), findsOneWidget);
    await tester.enterText(field('Name'), 'Projected 50 · 8%');
    await tester.tap(find.text('A fixed yearly rate'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Yearly rate (%)'), '8');
    await tester.enterText(field('Monthly contribution (€), optional'), '500');
    await tester.pump();
    expect(
      find.textContaining("from today's value €8,975.89 and €500.00 a month"),
      findsOneWidget,
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Projections'), findsOneWidget);
    expect(find.text('Projected 50 · 8%'), findsOneWidget);
    expect(find.text('Fixed 8% a year · +€500.00 a month'), findsOneWidget);
    expect(find.text('Add projection'), findsNothing);
    final saved = await tester.runAsync(
      () => StocksRepository(app.database).watchProjections().first,
    );
    expect(saved!.single.stockId, isNull);
    expect(saved.single.fixedRate, 0.08);
    expect(saved.single.monthly, 500);
    expect(saved.single.method, GrowthMethod.fixedRate);
  });

  testWidgets('a projection is edited and deleted from its menu', (
    tester,
  ) async {
    await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: (db) async {
        await seedVuaa()(db);
        await StocksRepository(db).saveProjection(
          Projection(
            uuid: newUuid(),
            name: 'Projected 50',
            targetDate: LocalDate.parse('2040-09-01'),
            method: GrowthMethod.totalReturn,
          ),
        );
      },
      location: '/stocks',
      tall: true,
    );
    expect(find.text('Projected 50'), findsOneWidget);
    expect(
      find.textContaining('Total return as yearly · 9.56%'),
      findsOneWidget,
    );
    expect(find.text('Add projection'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Add chart'), findsOneWidget);

    await tester.tap(find.byTooltip('Projection options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit').last);
    await tester.pumpAndSettle();
    expect(find.text('Edit projection'), findsOneWidget);
    await tester.enterText(field('Name'), 'At 50');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('At 50'), findsOneWidget);

    await tester.tap(find.byTooltip('Projection options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this projection?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('At 50'), findsNothing);
    expect(find.text('Projections'), findsNothing);
    expect(find.text('Add projection'), findsOneWidget);
  });

  testWidgets('a projection page for a stock or projection that is not there '
      'says so', (tester) async {
    await pumpApp(tester, location: '/stocks/42/projections/new');
    expect(find.text("This stock isn't here"), findsOneWidget);
    expect(find.text('New projection'), findsNothing);

    appContainer(tester).read(routerProvider).go('/stocks/projections/7');
    await tester.pumpAndSettle();
    expect(find.text("This projection isn't here"), findsOneWidget);

    appContainer(tester).read(routerProvider).go('/stocks/abc/projections/new');
    await tester.pumpAndSettle();
    expect(find.text('Page not found'), findsOneWidget);
  });

  testWidgets("a stock's page starts empty; a chart and a projection added "
      'there are its own', (tester) async {
    final app = await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedVuaa(),
      location: '/stocks/1',
      tall: true,
    );
    expect(find.text('Add chart'), findsOneWidget);
    expect(find.text('Add projection'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add chart'));
    expect(find.text('Price with your buys'), findsOneWidget);
    expect(find.text('Allocation'), findsNothing);
    await tapAndSettle(tester, find.text('Profit per buy'));
    expect(find.text('Profit per buy'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add projection'));
    await tester.enterText(field('Name'), 'VUAA at 50');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'VUAA'), findsOneWidget);
    expect(find.text('VUAA at 50'), findsOneWidget);
    final (saved, charts) = (await tester.runAsync(() async {
      final repository = StocksRepository(app.database);
      return (
        await repository.watchProjections().first,
        await repository.watchCharts(const ChartScope.stock(1)).first,
      );
    }))!;
    expect(saved.single.stockId, 1);
    expect(saved.single.method, GrowthMethod.holdingTime);
    expect([for (final chart in charts) chart.kind], [ChartKind.profitPerBuy]);
  });
}
