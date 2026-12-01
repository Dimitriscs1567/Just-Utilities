import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_utilities/src/repositories/rent/rent_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_yahoo.dart';
import '../support/rent_seed.dart';
import '../support/test_app.dart';

/// The ECB's answers: today's rates (27 Nov 2026) are 11 kronor a euro,
/// and a date's rates (from 27 Nov 2026, the working day before 28 Nov)
/// 11.25; [dated] answers a date's rates with that status instead.
RecordingClient ecb({int dated = 200}) => RecordingClient((request) async {
  final latest = request.url.path.endsWith('/latest');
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
      find.text('In SEK · no last month, so a new month comes on each 1st.'),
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

  testWidgets("the overview adds up every rent in the chip's currency", (
    tester,
  ) async {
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
    expect(find.text('€400 paid ahead'), findsOneWidget);
    expect(find.text('€1,200 of €1,200 paid · until Feb 2027'), findsOneWidget);

    await tapAndSettle(tester, find.text('SEK'));
    await tapAndSettle(tester, find.text('EUR (€)'));
    expect(find.text('€909'), findsOneWidget);
    expect(
      find.text('Rent €4,564 · paid €4,055 · €400 paid ahead'),
      findsOneWidget,
    );
    expect(find.text('November: €1,264 due'), findsOneWidget);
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
