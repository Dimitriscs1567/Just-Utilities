import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_utilities/src/models/rent/rent_chart.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/repositories/rent/rent_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_yahoo.dart';
import '../support/rent_seed.dart';
import '../support/test_app.dart';

/// The ECB's answers: today's rates (27 Nov 2026) are 11 kronor a euro,
/// and a date's rates (from 27 Nov 2026, the working day before 28 Nov)
/// 11.25; [dated] answers a date's rates with that status instead. While
/// [down] says so, nothing is answered.
RecordingClient ecb({int dated = 200, bool Function()? down}) =>
    RecordingClient((request) async {
      final latest = request.url.path.endsWith('/latest');
      if (down?.call() ?? false) return http.Response('', 503);
      if (!latest && dated != 200) return http.Response('', dated);
      return http.Response(
        jsonEncode({
          'amount': 1.0,
          'base': 'EUR',
          'date': '2026-11-27',
          'rates': {'SEK': latest ? 11.0 : 11.25},
        }),
        200,
      );
    });

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Rent on home and open at [location], with [seed] stored.
Future<TestApp> openRent(
  WidgetTester tester, {
  Future<void> Function(AppDatabase db)? seed,
  String location = '/rent',
  http.Client? fx,
}) => pumpApp(
  tester,
  home: const ['rent'],
  seed: seed,
  fx: fx,
  location: location,
  tall: true,
);

Finder rich(String text) => find.textContaining(text, findRichText: true);

/// A rent page's tab.
Finder tab(String title) =>
    find.descendant(of: find.byType(TabBar), matching: find.text(title));

/// Picks [currency] on the app bar's chip.
Future<void> pickCurrency(WidgetTester tester, String currency) async {
  await tapAndSettle(tester, find.byTooltip('Currency of the amounts'));
  expect(find.text('Show amounts in'), findsOneWidget);
  await tapAndSettle(tester, find.textContaining('$currency ('));
}

void main() {
  testWidgets('a rent, a payment in euros and a change of rent added '
      'through the forms', (tester) async {
    final client = ecb();
    final app = await openRent(tester, fx: client);
    expect(find.text('Add your first rent'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add rent'));
    expect(find.text('Add rent'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Apartment');
    await tester.enterText(find.byType(TextFormField).at(1), '9000');
    await tester.pump();
    await tapAndSettle(tester, find.text('SEK'));
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('None'), findsOneWidget);
    await tapAndSettle(tester, find.text('Save'));

    // A new rent opens on its Months tab; this month is due.
    expect(find.text('Apartment'), findsOneWidget);
    expect(find.text('kr9,000 a month · since Nov 2026'), findsOneWidget);
    expect(find.text('kr9,000 left'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add payment'));
    expect(find.text('Add payment'), findsOneWidget);
    await tapAndSettle(tester, find.text('EUR'));
    await tester.enterText(find.byType(TextFormField), '800');
    await tester.pumpAndSettle();
    expect(
      find.text('= kr9,000 at the ECB rate of 27 Nov 2026: 1 € = 11.25 kr'),
      findsOneWidget,
    );
    expect(find.text('It pays, oldest month first:'), findsOneWidget);
    expect(rich('November 2026: kr9,000 · now paid in full'), findsOneWidget);
    await tapAndSettle(tester, find.text('Save'));

    // Back where it was opened: the Months tab.
    expect(find.text('kr9,000 of kr9,000 paid'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(
      [for (final request in client.requests) request.toString()],
      ['https://api.frankfurter.dev/v1/2026-11-28?base=EUR'],
    );

    await tapAndSettle(tester, tab('Payments'));
    expect(find.text('€800 = kr9,000'), findsOneWidget);
    expect(
      find.text('28 Nov 2026 · ECB 1 € = 11.25 kr of 27 Nov'),
      findsOneWidget,
    );

    await tapAndSettle(tester, tab('Rent'));
    await tapAndSettle(tester, find.text('Change rent'));
    expect(find.text('Change rent · Apartment'), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '9500');
    await tester.pump();
    expect(
      find.text('From December 2026 on: kr9,500 a month instead of kr9,000.'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('From December 2026'), findsOneWidget);
    expect(find.text('kr9,500'), findsOneWidget);
    expect(find.text('From November 2026'), findsOneWidget);
    expect(find.text('The first month'), findsOneWidget);
    expect(
      find.text(
        'Charged in SEK · no last month, so a new month comes on each 1st.',
      ),
      findsOneWidget,
    );

    final data = await tester.runAsync(
      () => RentRepository(app.database).data(),
    );
    final payment = data!.payments.single;
    expect(payment.amount, 800);
    expect(payment.conversion!.amount, 9000);
    expect(payment.conversion!.rate, 11.25);
    expect(payment.conversion!.date.toString(), '2026-11-27');
    expect(data.changes.single.month.toString(), '2026-12');
  });

  testWidgets("the overview is in the chip's currency: the totals and every "
      'rent', (tester) async {
    await openRent(tester, seed: seedRent(), fx: ecb());

    expect(find.text('Unpaid'), findsOneWidget);
    expect(find.text('kr10,000'), findsOneWidget);
    expect(
      find.text('Rent kr50,200 · paid kr44,600 · kr4,400 paid ahead'),
      findsOneWidget,
    );
    expect(find.text('November: kr13,900 due'), findsOneWidget);
    expect(
      find.text('Converted at the ECB rate of 27 Nov 2026: 1 € = 11 kr.'),
      findsOneWidget,
    );
    expect(find.text('kr10,000 unpaid'), findsOneWidget);
    expect(find.text('kr27,000 of kr37,000 paid'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('kr9,500 left'), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('kr500 left'), findsOneWidget);
    expect(find.text('Paid in full: Aug 2026 – Sep 2026'), findsOneWidget);
    // Studio is in euros: 400 a month.
    expect(find.text('kr4,400 paid ahead'), findsOneWidget);
    expect(
      find.text('kr13,200 of kr13,200 paid · until Feb 2027'),
      findsOneWidget,
    );
    expect(rich('€'), findsOneWidget); // The rate.

    await pickCurrency(tester, 'EUR');
    expect(find.text('€909'), findsOneWidget);
    expect(
      find.text('Rent €4,564 · paid €4,055 · €400 paid ahead'),
      findsOneWidget,
    );
    expect(find.text('November: €1,264 due'), findsOneWidget);
    expect(find.text('€909 unpaid'), findsOneWidget);
    expect(find.text('€2,455 of €3,364 paid'), findsOneWidget);
    expect(find.text('€864 left'), findsOneWidget);
    expect(find.text('€45 left'), findsOneWidget);
    expect(find.text('€400 paid ahead'), findsOneWidget);
    expect(find.text('€1,200 of €1,200 paid · until Feb 2027'), findsOneWidget);
    expect(rich('kr'), findsOneWidget);
  });

  testWidgets("a rent's page is all in the currency picked on its chip", (
    tester,
  ) async {
    await openRent(
      tester,
      seed: seedRent(
        studio: false,
        charts: {
          const RentScope.rent(1): [RentChartKind.perYear],
        },
      ),
      fx: ecb(),
      location: '/rent/1',
    );
    expect(find.text('kr10,000'), findsOneWidget);
    // Nothing to convert, so no rate is asked for.
    expect(rich('Converted at'), findsNothing);

    await pickCurrency(tester, 'EUR');
    const rate = 'Converted at the ECB rate of 27 Nov 2026: 1 € = 11 kr.';
    expect(find.text(rate), findsOneWidget);
    expect(find.text('€909'), findsOneWidget);
    expect(find.text('€864 a month · since Aug 2026'), findsOneWidget);
    expect(find.text('€2,455 of €3,364 paid'), findsOneWidget);
    // What the year's rent comes to, in its chart and above its months.
    expect(find.text('2026 so far'), findsOneWidget);
    expect(find.text('€3,364'), findsNWidgets(2));
    expect(rich('paid €2,455'), findsOneWidget);
    expect(find.text('Rent €864'), findsOneWidget);
    expect(find.text('€864 left'), findsOneWidget);
    expect(find.text('€818 of €864 paid'), findsOneWidget);
    expect(find.text('€45 left'), findsOneWidget);
    expect(find.text('Rent €818'), findsNWidgets(2));
    // Only the rate is in kronor.
    expect(rich('kr'), findsOneWidget);

    // A payment made in euros is what was paid, at the rate it was saved
    // at; one in kronor is converted at today's.
    await tapAndSettle(tester, tab('Payments'));
    expect(find.text(rate), findsOneWidget);
    expect(find.text('€800'), findsNWidgets(2));
    expect(find.text('29 Sep 2026 · ECB 1 € = 11.25 kr'), findsOneWidget);
    expect(find.text('€818'), findsNWidgets(4));
    expect(rich('kr'), findsNWidgets(2));
    await tapAndSettle(tester, find.byTooltip('Payment options').first);
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('29 Sep 2026 · €800'), findsOneWidget);
    await tapAndSettle(tester, find.text('Cancel'));
    await tapAndSettle(tester, find.byTooltip('Payment options').last);
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('28 Jul 2026 · €818'), findsOneWidget);
    await tapAndSettle(tester, find.text('Cancel'));

    await tapAndSettle(tester, tab('Rent'));
    expect(find.text(rate), findsOneWidget);
    expect(find.text('€864'), findsOneWidget);
    expect(find.text('€818'), findsOneWidget);
    expect(rich('Charged in SEK'), findsOneWidget);
    expect(rich('kr'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Change options'));
    await tapAndSettle(tester, find.text('Delete'));
    expect(
      find.text('From October 2026 · €864. The rent stays €818 from then on.'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Cancel'));

    // Back on the overview: the same currency.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('EUR'), findsOneWidget);
    expect(find.text('€909 unpaid'), findsOneWidget);
  });

  testWidgets("the forms stay in the rent's currency", (tester) async {
    final app = await openRent(
      tester,
      seed: seedRent(studio: false, currency: FinanceCurrency.eur),
      fx: ecb(),
      location: '/rent/1',
    );
    expect(find.text('€909'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add payment'));
    await tapAndSettle(tester, find.text('SEK'));
    expect(find.text('Amount (kr)'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '1100');
    await tester.pumpAndSettle();
    expect(rich('October 2026: kr500 · now paid in full'), findsOneWidget);
    expect(rich('November 2026: kr600 · kr8,900 left'), findsOneWidget);
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('€809'), findsOneWidget);
    await tapAndSettle(tester, tab('Payments'));
    expect(find.text('28 Nov 2026'), findsOneWidget);
    expect(find.text('€100'), findsNWidgets(2));

    await tapAndSettle(tester, tab('Rent'));
    await tapAndSettle(tester, find.text('Change rent'));
    await tester.enterText(find.byType(TextFormField), '9900');
    await tester.pump();
    expect(
      find.text('From December 2026 on: kr9,900 a month instead of kr9,500.'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('€900'), findsOneWidget);

    // Saved as typed.
    final data = await tester.runAsync(
      () => RentRepository(app.database).data(),
    );
    expect(data!.payments.last.amount, 1100);
    expect(data.payments.last.conversion, isNull);
    expect(data.changes.last.amount, 9900);
  });

  testWidgets('while the ECB rate is missing, the amounts are as typed', (
    tester,
  ) async {
    var down = true;
    await openRent(
      tester,
      seed: seedRent(currency: FinanceCurrency.eur),
      fx: ecb(down: () => down),
    );

    expect(rich("Couldn't fetch today's ECB rate"), findsOneWidget);
    expect(find.text('Unpaid'), findsNothing);
    expect(find.text('kr10,000 unpaid'), findsOneWidget);
    expect(find.text('€400 paid ahead'), findsOneWidget);

    await tapAndSettle(tester, find.text('Apartment'));
    expect(rich("Couldn't fetch today's ECB rate"), findsOneWidget);
    expect(find.text('EUR'), findsOneWidget);
    expect(find.text('kr10,000'), findsOneWidget);
    await tapAndSettle(tester, tab('Payments'));
    expect(find.text('€800 = kr9,000'), findsOneWidget);

    // Once it's here, everything changes.
    down = false;
    await tapAndSettle(tester, find.text('Try again'));
    expect(rich("Couldn't fetch"), findsNothing);
    expect(find.text('€800'), findsNWidgets(2));
    await tapAndSettle(tester, tab('Months'));
    expect(find.text('€909'), findsOneWidget);
  });

  testWidgets("a rent's Months, Payments and Rent tabs", (tester) async {
    await openRent(tester, seed: seedRent(), fx: ecb(), location: '/rent/1');

    expect(find.text('Unpaid'), findsOneWidget);
    expect(find.text('kr10,000'), findsOneWidget);
    expect(find.text('kr9,500 a month · since Aug 2026'), findsOneWidget);
    expect(find.text('kr27,000 of kr37,000 paid'), findsOneWidget);
    expect(find.text('Add chart'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('kr37,000'), findsOneWidget);
    expect(find.text('Rent kr9,500'), findsOneWidget);
    expect(find.text('kr9,500 left'), findsOneWidget);
    expect(find.text('kr9,000 of kr9,500 paid'), findsOneWidget);
    expect(find.text('kr500 left'), findsOneWidget);
    expect(find.text('Rent kr9,000'), findsNWidgets(2));
    expect(find.text('Paid'), findsNWidgets(2));

    await tapAndSettle(tester, tab('Payments'));
    expect(find.text('September 2026'), findsOneWidget);
    expect(find.text('€800 = kr9,000'), findsOneWidget);
    expect(find.text('29 Sep 2026 · ECB 1 € = 11.25 kr'), findsOneWidget);
    expect(find.text('July 2026'), findsOneWidget);
    expect(find.text('28 Jul 2026'), findsOneWidget);

    await tapAndSettle(tester, tab('Rent'));
    expect(find.text('From October 2026'), findsOneWidget);
    expect(find.text('kr9,500'), findsOneWidget);
    expect(find.text('From August 2026'), findsOneWidget);
    expect(find.text('The first month'), findsOneWidget);
    expect(find.text('Change rent'), findsOneWidget);
  });

  testWidgets('editing a payment keeps its saved rate while its date and '
      'currencies stay', (tester) async {
    // Without an ECB client: any request fails the test.
    final app = await openRent(
      tester,
      seed: seedRent(studio: false),
      location: '/rent/1/payments/3',
    );
    expect(find.text('Edit payment'), findsOneWidget);
    expect(
      find.text('= kr9,000 at the ECB rate of 29 Sep 2026: 1 € = 11.25 kr'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextFormField), '900');
    await tester.pump();
    expect(
      find.text('= kr10,125 at the ECB rate of 29 Sep 2026: 1 € = 11.25 kr'),
      findsOneWidget,
    );
    // Without the 9,000 kr it paid, it pays October and part of November.
    expect(rich('October 2026: kr9,500 · now paid in full'), findsOneWidget);
    expect(rich('November 2026: kr625 · kr8,875 left'), findsOneWidget);
    await tapAndSettle(tester, find.text('Save'));

    final data = await tester.runAsync(
      () => RentRepository(app.database).data(),
    );
    final payment = data!.payments.firstWhere((payment) => payment.id == 3);
    expect(payment.amount, 900);
    expect(payment.conversion!.amount, 10125);
    expect(payment.conversion!.rate, 11.25);
  });

  testWidgets("a payment in the other currency waits for its date's ECB "
      'rate', (tester) async {
    final app = await openRent(
      tester,
      seed: seedRent(studio: false),
      location: '/rent/1/payments/new',
      fx: ecb(dated: 503),
    );
    // It starts in the currency of the latest payment: euros.
    expect(
      find.text(
        "Couldn't fetch the ECB rate of 28 Nov 2026: The ECB rates answered "
        '503. A payment in EUR is saved converted into SEK, so it waits for '
        'the rate.',
      ),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '100');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('Add payment'), findsOneWidget);

    // In kronor it needs no rate.
    await tapAndSettle(tester, find.text('SEK'));
    expect(find.text('Try again'), findsNothing);
    await tapAndSettle(tester, find.text('Save'));
    final data = await tester.runAsync(
      () => RentRepository(app.database).data(),
    );
    expect(data!.payments, hasLength(4));
    expect(data.payments.last.conversion, isNull);
  });

  testWidgets("a change can't go in a month that has one, and deleting one "
      'says what the rent stays', (tester) async {
    final app = await openRent(
      tester,
      seed: seedRent(studio: false),
      location: '/rent/1/changes/new',
    );
    expect(find.text('Change rent · Apartment'), findsOneWidget);
    await tapAndSettle(tester, find.text('December 2026'));
    await tapAndSettle(tester, find.text('Oct'));
    expect(
      find.text('October 2026 has a change already; edit that one instead.'),
      findsOneWidget,
    );
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save'),
    );
    expect(save.onPressed, isNull);

    await tapAndSettle(tester, find.byType(CloseButton));
    await tapAndSettle(tester, find.text('Discard'));
    await tapAndSettle(tester, find.byTooltip('Change options'));
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('Delete this change?'), findsOneWidget);
    expect(
      find.text(
        'From October 2026 · kr9,500. The rent stays kr9,000 from then on.',
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Delete'));
    final data = await tester.runAsync(
      () => RentRepository(app.database).data(),
    );
    expect(data!.changes, isEmpty);
  });

  testWidgets('deleting a rent asks first, then deletes its payments and '
      'changes', (tester) async {
    final app = await openRent(
      tester,
      seed: seedRent(studio: false),
      location: '/rent/1',
    );
    await tapAndSettle(tester, find.byTooltip('Rent options'));
    await tapAndSettle(tester, find.text('Delete rent'));
    expect(find.text('Delete Apartment?'), findsOneWidget);
    expect(
      find.text(
        'This deletes its 3 payments and 1 rent change from this device. It '
        "can't be undone.",
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Delete'));

    expect(find.text('Add your first rent'), findsOneWidget);
    final data = await tester.runAsync(
      () => RentRepository(app.database).data(),
    );
    expect(data!.rents, isEmpty);
    expect(data.changes, isEmpty);
    expect(data.payments, isEmpty);
  });

  testWidgets('a rent that starts later says when', (tester) async {
    await openRent(
      tester,
      seed: (db) async {
        await RentRepository(db)
            .saveRent(rent('Parking', first: '2027-01', amount: 500));
      },
    );
    expect(find.text('Starts Jan 2027'), findsOneWidget);
    expect(find.text('kr500 a month from January 2027'), findsOneWidget);

    await tapAndSettle(tester, find.text('Parking'));
    expect(find.text('Starts January 2027'), findsOneWidget);
    expect(
      find.text(
        'Its first month is due on 1 Jan 2027; payments made before then '
        'pay it.',
      ),
      findsOneWidget,
    );
    expect(find.text('kr500 a month from Jan 2027'), findsOneWidget);
  });
}
