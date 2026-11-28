import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/core/ids.dart';
import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/routing/app_router.dart';
import 'package:just_utilities/src/utilities/stocks/data/stocks_repository.dart';
import 'package:just_utilities/src/utilities/stocks/domain/chart_spec.dart';
import 'package:just_utilities/src/utilities/stocks/domain/projection.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_yahoo.dart';
import '../support/sheet_data.dart';
import '../support/stocks_seed.dart';
import '../support/test_app.dart';

final yahoo = FakeYahoo(prices: {'VUAA.DE': 129.28});

Finder field(String label) => find.widgetWithText(TextFormField, label);

void main() {
  testWidgets("the overview starts with its default charts, and the year's "
      'earnings add up', (tester) async {
    await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedVuaa(),
      location: '/stocks',
      tall: true,
    );

    expect(find.text('Value vs invested'), findsOneWidget);
    expect(find.text('Yearly earnings'), findsOneWidget);
    expect(find.text('2025'), findsOneWidget);
    expect(find.text('+€82.55'), findsOneWidget);
    expect(find.text('2026 so far'), findsOneWidget);
    expect(find.text('+€700.77'), findsOneWidget);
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
      seed: seedVuaa(),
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

  testWidgets("a chart's period is kept", (tester) async {
    final app = await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedVuaa(),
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
    expect(find.text('No projections yet.'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Add'));
    await tester.pumpAndSettle();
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
    expect(find.text('Projected 50 · 8%'), findsOneWidget);
    expect(find.text('Fixed 8% a year · +€500.00 a month'), findsOneWidget);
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
    expect(find.text('No projections yet.'), findsOneWidget);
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

  testWidgets("a stock's page has profit per buy, and a projection added there "
      'is for that stock', (tester) async {
    final app = await pumpApp(
      tester,
      yahoo: yahoo.client,
      seed: seedVuaa(),
      location: '/stocks/1',
      tall: true,
    );
    expect(find.text('Profit per buy'), findsOneWidget);
    expect(find.text('No projections for VUAA yet.'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Add'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Name'), 'VUAA at 50');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'VUAA'), findsOneWidget);
    expect(find.text('VUAA at 50'), findsOneWidget);
    final saved = await tester.runAsync(
      () => StocksRepository(app.database).watchProjections().first,
    );
    expect(saved!.single.stockId, 1);
    expect(saved.single.method, GrowthMethod.holdingTime);
  });
}
