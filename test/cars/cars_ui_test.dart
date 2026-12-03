import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_utilities/src/models/cars/cars_chart.dart';
import 'package:just_utilities/src/repositories/cars/cars_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cars_seed.dart';
import '../support/fake_yahoo.dart';
import '../support/test_app.dart';

/// The ECB's answers: a date's rates are 11.5 kronor a euro, from 27 Nov
/// 2026 (the working day before 28 Nov); [dated] answers them with that
/// status instead.
RecordingClient ecb({int dated = 200}) => RecordingClient((request) async {
  if (dated != 200) return http.Response('', dated);
  return http.Response(
    jsonEncode({
      'amount': 1.0,
      'base': 'EUR',
      'date': '2026-11-27',
      'rates': {'SEK': 11.5},
    }),
    200,
  );
});

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Cars on home and open at [location], with [seed] stored.
Future<TestApp> openCars(
  WidgetTester tester, {
  Future<void> Function(AppDatabase db)? seed,
  String location = '/cars',
  http.Client? fx,
}) => pumpApp(
  tester,
  home: const ['cars'],
  seed: seed,
  fx: fx,
  location: location,
  tall: true,
);

Finder rich(String text) => find.textContaining(text, findRichText: true);

/// A car page's tab.
Finder tab(String title) =>
    find.descendant(of: find.byType(TabBar), matching: find.text(title));

void main() {
  testWidgets('a car in euros, its kilometers and its tyres added through '
      'the forms', (tester) async {
    final client = ecb();
    final app = await openCars(tester, fx: client);
    expect(find.text('Add your first car'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add car'));
    expect(find.text('Add car'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'Volvo V60');
    await tester.enterText(find.byType(TextFormField).at(1), 'KJL 47P');
    await tapAndSettle(tester, find.text('EUR'));
    await tester.enterText(find.byType(TextFormField).at(2), '25000');
    await tester.pumpAndSettle();
    expect(
      find.text('= kr287,500 at the ECB rate of 27 Nov 2026: 1 € = 11.5 kr'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Save'));
    expect(
      [for (final request in client.requests) request.toString()],
      ['https://api.frankfurter.dev/v1/2026-11-28?base=EUR'],
    );

    // A new car opens on its Kilometers tab.
    expect(find.text('Volvo V60'), findsOneWidget);
    expect(find.text('KJL 47P'), findsOneWidget);
    expect(find.text('Bought 28 Nov 2026'), findsOneWidget);
    expect(rich('€25,000 = kr287,500'), findsOneWidget);
    expect(
      find.text('At the ECB rate of 27 Nov 2026: 1 € = 11.5 kr'),
      findsOneWidget,
    );
    expect(find.text('No kilometers yet'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add km'));
    expect(find.text('November 2026'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '1500');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('November 1,500 km · 1,500 km a month'), findsOneWidget);
    expect(find.text('1,500 km since Nov 2026'), findsOneWidget);
    expect(find.text('November'), findsOneWidget);

    await tapAndSettle(tester, tab('Tyres'));
    expect(find.text('No tyres yet'), findsOneWidget);
    await tapAndSettle(tester, find.text('Add winter tyres'));
    expect(find.text('Add tyres'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Nokian Hakkapeliitta R5',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '205/55 R16');
    await tester.enterText(find.byType(TextFormField).at(2), '8000');
    await tester.pump();
    expect(find.text('Not fitted yet'), findsOneWidget);
    await tapAndSettle(tester, find.text('Save'));

    // Back on the Tyres tab: in storage until it's fitted.
    expect(find.text('No tyres on the car'), findsOneWidget);
    expect(find.text('Not fitted yet'), findsOneWidget);
    expect(find.text('8,000 km'), findsOneWidget);

    await tapAndSettle(tester, find.text('Fit tyres'));
    expect(find.text('Fit tyres'), findsOneWidget);
    // On the day the car was bought nothing came before.
    expect(find.text('Km in November before'), findsNothing);
    expect(find.textContaining('November: 1,500 km'), findsOneWidget);
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('On the car since 28 Nov'), findsOneWidget);
    expect(
      find.text('Winter · 205/55 R16 · 9,500 km, 1,500 km this season'),
      findsOneWidget,
    );

    final data = await tester.runAsync(
      () => CarsRepository(app.database).data(),
    );
    expect(data!.cars.single.cost, 25000);
    expect(data.cars.single.conversion.amount, 287500);
    expect(data.fittings.single.kmBefore, 0);
  });

  testWidgets("a fitting in a month's middle asks the km before it, at most "
      "the month's, and shares the month", (tester) async {
    await openCars(tester, seed: seedCars(), location: '/cars/1');
    await tapAndSettle(tester, tab('Tyres'));
    expect(find.text('On the car since 28 Oct'), findsOneWidget);
    expect(
      find.text('Winter · 205/55 R16 · 11,000 km, 1,900 km this season'),
      findsOneWidget,
    );
    expect(find.text('Off since 28 Oct'), findsOneWidget);
    expect(find.text('9,100 km'), findsOneWidget);
    expect(find.text('Add all-year tyres'), findsOneWidget);
    expect(find.text('28 Oct 2026 · winter on'), findsOneWidget);
    expect(
      find.text(
        'Nokian Hakkapeliitta R5 · the summer tyres did 1,000 km of October '
        'before',
      ),
      findsOneWidget,
    );

    await tapAndSettle(tester, find.text('Fit tyres'));
    // The summer tyres, as the winter ones are on.
    expect(find.text('Summer · Michelin Primacy 4'), findsOneWidget);
    expect(find.text('Km in November before'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '1600');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(
      find.text("November has 1,500 km in all; it can't be more."),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), '1200');
    await tester.pumpAndSettle();
    expect(
      find.text('November: 1,500 km · winter 1,200 km · summer 300 km'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Save'));

    expect(find.text('On the car since 28 Nov'), findsOneWidget);
    expect(
      find.text('Summer · 205/55 R16 · 9,400 km, 300 km this season'),
      findsOneWidget,
    );
    expect(find.text('10,700 km'), findsOneWidget);

    await tapAndSettle(tester, tab('Kilometers'));
    expect(find.text('Winter 1,200 km · summer 300 km'), findsOneWidget);
    expect(find.text('Summer 1,000 km · winter 400 km'), findsOneWidget);
  });

  testWidgets("a month's km say what the tyres did, and can't be less than "
      'a fitting says', (tester) async {
    // October is the Volvo's eighth month.
    await openCars(tester, seed: seedCars(), location: '/cars/1/km/8');
    expect(find.text('Edit km'), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);
    expect(
      find.text('Summer tyres 1,000 km before 28 Oct · winter tyres 400 km'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), '900');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(
      find.text(
        "October's km can't be less than the 1,000 km the summer tyres did "
        'before 28 Oct.',
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), '1600');
    await tester.pumpAndSettle();
    expect(
      find.text('Summer tyres 1,000 km before 28 Oct · winter tyres 600 km'),
      findsOneWidget,
    );
  });

  // Each in a test of its own: go_router keys a page by its route's
  // pattern, so a second app in one test would keep the first form.
  testWidgets("a month whose only fitting is the purchase day's names its "
      'set', (tester) async {
    await openCars(tester, seed: seedCars(), location: '/cars/1/km/1');
    expect(find.text('March 2026'), findsOneWidget);
    expect(
      find.text('On the winter tyres (Nokian Hakkapeliitta R5)'),
      findsOneWidget,
    );
    // The database may still be reading for the pages below.
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('a new month starts after the latest one, at most this month, '
      'which has km already', (tester) async {
    await openCars(tester, seed: seedCars(), location: '/cars/1/km/new');
    expect(
      find.text('November 2026 has km already; edit that one instead.'),
      findsOneWidget,
    );
    expect(
      find.text('On the winter tyres (Nokian Hakkapeliitta R5)'),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets("the overview's totals are in the chip's currency, each car's "
      "cost at its purchase date's rate", (tester) async {
    await openCars(tester, seed: seedCars());
    expect(find.text('Driven in 2026'), findsOneWidget);
    expect(find.text('12,850 km'), findsOneWidget);
    expect(find.text('November 1,850 km · 1,427.8 km a month'), findsOneWidget);
    expect(find.text('2 cars · bought for kr416,500'), findsOneWidget);
    expect(
      find.text('12,100 km in 2026 · 12,100 km since Mar 2026'),
      findsOneWidget,
    );
    expect(find.text('Winter · Nokian Hakkapeliitta R5'), findsOneWidget);
    expect(find.text('11,000 km'), findsOneWidget);
    expect(find.text('On since 28 Oct'), findsOneWidget);
    expect(find.text('750 km in 2026 · 750 km since Oct 2026'), findsOneWidget);
    expect(find.text('All-year · Michelin CrossClimate 2'), findsOneWidget);
    expect(find.text('25,750 km'), findsOneWidget);
    expect(find.text('On since 2 Sep 2021'), findsOneWidget);

    // No rate is fetched: each cost has its own.
    await tapAndSettle(tester, find.text('SEK'));
    await tapAndSettle(tester, find.text('EUR (€)'));
    expect(find.text('2 cars · bought for €37,788'), findsOneWidget);
  });

  testWidgets('each screen adds charts of its own kinds', (tester) async {
    await openCars(tester, seed: seedCars(), location: '/cars/1');
    await tapAndSettle(tester, find.text('Add chart'));
    expect(find.text('Km per month'), findsOneWidget);
    expect(find.text('Total km over time'), findsOneWidget);
    expect(find.text('Km by car'), findsNothing);
    expect(find.text('Km per tyre set'), findsNothing);
    await tapAndSettle(tester, find.text('Km per year'));
    expect(find.text('2026 so far'), findsOneWidget);
    expect(find.text('1,344.4 km a month · 9 months'), findsOneWidget);

    await tapAndSettle(tester, tab('Tyres'));
    await tapAndSettle(tester, find.text('Add chart'));
    expect(find.text('Km per month'), findsNothing);
    expect(find.text('Tyres on the car'), findsOneWidget);
    await tapAndSettle(tester, find.text('Km per tyre set'));
    expect(find.text('Winter · 8,000 km before'), findsOneWidget);
    expect(find.text('Summer'), findsWidgets);

    await openCars(tester, seed: seedCars());
    await tapAndSettle(tester, find.text('Add chart'));
    await tapAndSettle(tester, find.text('Km by car'));
    expect(find.text('12,100 km · 94.2%'), findsOneWidget);
    expect(find.text('750 km · 5.8%'), findsOneWidget);
  });

  testWidgets('every tyre chart draws the seeded tyres', (tester) async {
    await openCars(
      tester,
      seed: seedCars(
        charts: {
          const CarsScope.tyres(1): [
            CarsChartKind.tyreKmOverTime,
            CarsChartKind.kmPerMonthByTyres,
            CarsChartKind.tyreTimeline,
          ],
          const CarsScope.car(1): [
            CarsChartKind.kmPerMonth,
            CarsChartKind.totalKm,
          ],
        },
      ),
      location: '/cars/1',
    );
    expect(tester.takeException(), isNull);
    expect(rich('12,100 km · 1,344.4 km a month'), findsOneWidget);
    expect(rich('12,100 km in all'), findsOneWidget);

    await tapAndSettle(tester, tab('Tyres'));
    expect(tester.takeException(), isNull);
    expect(find.text('Tyre km over time'), findsOneWidget);
    expect(find.text('Km per month by tyres'), findsOneWidget);
    expect(find.text('Tyres on the car'), findsOneWidget);
    // Each chart names the sets.
    expect(find.text('Nokian Hakkapeliitta R5'), findsWidgets);
    expect(rich('12,100 km'), findsWidgets);
  });

  testWidgets("km take one decimal, typed with a point or a comma: a month's "
      "and a fitting's km before", (tester) async {
    // November is the Volvo's ninth month.
    final app = await openCars(
      tester,
      seed: seedCars(toyota: false),
      location: '/cars/1/km/9',
    );
    expect(find.text('Edit km'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '1500.45');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(
      find.text('Enter a number with one decimal at most, like 1250.5'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), '1500,4');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));

    // Back on the Kilometers tab.
    expect(
      find.text('November 1,500.4 km · 1,344.5 km a month'),
      findsOneWidget,
    );
    expect(find.text('12,100.4 km since Mar 2026'), findsOneWidget);
    expect(find.text('1,500.4 km'), findsOneWidget);

    await tapAndSettle(tester, tab('Tyres'));
    expect(
      find.text('Winter · 205/55 R16 · 11,000.4 km, 1,900.4 km this season'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Fit tyres'));
    expect(find.text('Km in November before'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '1500.5');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(
      find.text("November has 1,500.4 km in all; it can't be more."),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), '1200.5');
    await tester.pumpAndSettle();
    // 1,500.4 − 1,200.5 is 299.9000000000001 in doubles.
    expect(
      find.text('November: 1,500.4 km · winter 1,200.5 km · summer 299.9 km'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Save'));
    expect(
      find.text('Summer · 205/55 R16 · 9,399.9 km, 299.9 km this season'),
      findsOneWidget,
    );
    expect(find.text('10,700.5 km'), findsOneWidget);

    final data = await tester.runAsync(
      () => CarsRepository(app.database).data(),
    );
    expect([for (final entry in data!.km) entry.km], contains(1500.4));
    expect(
      [for (final fitting in data.fittings) fitting.kmBefore],
      [0, 500, 1000, 1200.5],
    );
  });

  testWidgets("tyres' already done km take one decimal", (tester) async {
    await openCars(
      tester,
      seed: seedCars(toyota: false),
      location: '/cars/1/tyres/new/allYear',
    );
    expect(find.text('Add tyres'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Michelin CrossClimate 2',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '205/55 R16');
    await tester.enterText(find.byType(TextFormField).at(2), '25000.55');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(
      find.text('Enter a number with one decimal at most, like 12000.5'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField).at(2), '25000.5');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));

    expect(find.text('Michelin CrossClimate 2'), findsOneWidget);
    expect(find.text('25,000.5 km'), findsOneWidget);
  });

  testWidgets('new tyres of a kind move the old ones to past tyres', (
    tester,
  ) async {
    await openCars(
      tester,
      seed: seedCars(),
      location: '/cars/1/tyres/new/summer',
    );
    expect(find.text('Add tyres'), findsOneWidget);
    expect(
      find.text(
        'These replace the Michelin Primacy 4 (9,100 km), which move to past '
        'tyres.',
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Michelin Primacy 5',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '205/55 R16');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));

    expect(find.text('Michelin Primacy 5'), findsOneWidget);
    expect(find.text('Not fitted yet'), findsOneWidget);
    expect(find.text('Past tyres'), findsOneWidget);
    expect(find.text('Summer · Apr 2026 – Oct 2026'), findsOneWidget);
  });

  testWidgets('deleting a car says what it deletes', (tester) async {
    await openCars(tester, seed: seedCars(), location: '/cars/1');
    await tapAndSettle(tester, find.byTooltip('Car options'));
    await tapAndSettle(tester, find.text('Delete car'));
    expect(find.text('Delete Volvo V60?'), findsOneWidget);
    expect(
      find.text(
        'This deletes its 9 months of km, 2 tyre sets and 3 fittings from '
        "this device. It can't be undone.",
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('Toyota Yaris'), findsOneWidget);
    expect(find.text('Volvo V60'), findsNothing);
  });

  testWidgets("without the purchase date's rate the car isn't saved", (
    tester,
  ) async {
    await openCars(tester, location: '/cars/new', fx: ecb(dated: 500));
    await tester.enterText(find.byType(TextFormField).at(0), 'Volvo V60');
    await tester.enterText(find.byType(TextFormField).at(1), 'KJL 47P');
    await tester.enterText(find.byType(TextFormField).at(2), '289000');
    await tester.pumpAndSettle();
    expect(
      find.textContaining("Couldn't fetch the ECB rate of 28 Nov 2026"),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('Add car'), findsOneWidget);
  });
}
