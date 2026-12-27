import 'dart:convert';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_utilities/src/models/projects/payment.dart';
import 'package:just_utilities/src/models/projects/projects_chart.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/repositories/projects/projects_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/ui/widgets/shared/row_lock.dart';
import 'package:material_ui/material_ui.dart';

import '../support/projects_seed.dart';
import '../support/test_app.dart';

/// The ECB's answer: 11 kronor a euro.
final ecbAnswer = jsonEncode({
  'amount': 1.0,
  'base': 'EUR',
  'date': '2026-11-27',
  'rates': {'SEK': 11.0, 'USD': 1.05},
});

final fx = MockClient((request) async => http.Response(ecbAnswer, 200));

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Projects on home and open at [location], with [seed] stored and the
/// ECB answering as [rates] does ([fx] by default).
Future<TestApp> openProjects(
  WidgetTester tester, {
  Future<void> Function(AppDatabase db)? seed,
  String location = '/projects',
  http.Client? rates,
}) => pumpApp(
  tester,
  home: const ['projects'],
  seed: seed,
  fx: rates ?? fx,
  location: location,
  tall: true,
);

/// Picks [currency] on the app bar's chip.
Future<void> pickCurrency(WidgetTester tester, String currency) async {
  await tapAndSettle(tester, find.byTooltip('Currency of the amounts'));
  expect(find.text('Show amounts in'), findsOneWidget);
  await tapAndSettle(tester, find.textContaining('$currency ('));
}

Finder rich(String text) => find.textContaining(text, findRichText: true);

/// A company page's tab.
Finder tab(String title) =>
    find.descendant(of: find.byType(TabBar), matching: find.text(title));

/// A project in the payment form's list.
Finder choice(String project) => find.widgetWithText(ListTile, project);

/// What [project]'s row in the payment form's list says under its name.
String choiceText(WidgetTester tester, String project) {
  final subtitle = tester.widget<ListTile>(choice(project)).subtitle! as Text;
  return subtitle.textSpan!.toPlainText();
}

/// Whether [project] can be ticked (or unticked) there.
bool canTap(WidgetTester tester, String project) =>
    tester.widget<ListTile>(choice(project)).enabled;

/// The number [project] has there (its place in the order the payment pays);
/// null without one.
String? placeOf(WidgetTester tester, String project) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.descendant(
          of: choice(project),
          matching: find.byType(Container),
        ),
        matching: find.byType(Text),
      ),
    )
    .firstOrNull
    ?.data;

/// Whether [project] is ticked there, not only reached.
bool isTicked(WidgetTester tester, String project) => tester
    .widgetList<Semantics>(
      find.ancestor(of: choice(project), matching: find.byType(Semantics)),
    )
    .map((semantics) => semantics.properties.checked)
    .nonNulls
    .single;

/// The ⋮ of [project]'s row on its company's Projects tab.
Finder projectMenu(String project) => find.descendant(
  of: find
      .ancestor(of: find.text(project), matching: find.byType(InkWell))
      .first,
  matching: find.byTooltip('Project options'),
);

void main() {
  testWidgets('a company, a project, hours and a payment added through the '
      'forms', (tester) async {
    final app = await openProjects(tester);
    expect(find.text('Add your first company'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add company'));
    expect(find.text('New company'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Acme');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));

    // A new company opens, on its Projects tab. Hours and payments need a
    // project.
    expect(find.text('Acme'), findsOneWidget);
    await tapAndSettle(tester, tab('Hours'));
    expect(find.text('Log hours'), findsNothing);
    await tapAndSettle(tester, tab('Payments'));
    expect(find.text('Add payment'), findsNothing);
    await tapAndSettle(tester, tab('Projects'));
    expect(find.text('Add your first project'), findsOneWidget);
    await tapAndSettle(tester, find.text('Add project'));
    expect(find.text('New project'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Website');
    await tester.enterText(find.byType(TextFormField).at(1), '50');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('Projects · 1'), findsOneWidget);
    expect(find.text('No hours yet'), findsOneWidget);

    await tapAndSettle(tester, tab('Hours'));
    expect(find.text('No hours yet'), findsOneWidget);
    await tapAndSettle(tester, find.text('Log hours'));
    expect(find.text('Log hours'), findsOneWidget);
    expect(find.text('Acme · €50/h'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '2,5');
    await tester.pump();
    expect(find.text('2.5 h × €50/h = €125'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), 'Homepage');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('Homepage'), findsOneWidget);
    expect(find.text('28 Nov · Website'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('2.5 h · €125'), findsOneWidget);

    await tapAndSettle(tester, tab('Payments'));
    expect(find.text('No payments yet'), findsOneWidget);
    await tapAndSettle(tester, find.text('Add payment'));
    expect(find.text('New payment · Acme'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '100');
    await tester.pump();
    expect(choiceText(tester, 'Website'), '€100 · €25 left');
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('Website'), findsOneWidget);
    expect(find.text('28 Nov 2026'), findsOneWidget);
    expect(find.text('€100'), findsNWidgets(2));

    await tapAndSettle(tester, tab('Projects'));
    expect(find.text('Still owed'), findsOneWidget);
    expect(find.text('€25'), findsOneWidget);
    expect(find.text('€100 of €125 paid'), findsOneWidget);
    expect(find.text('€25 left'), findsOneWidget);

    final data = await tester.runAsync(
      () => ProjectsRepository(app.database).data(),
    );
    expect(data!.entries.single.hours, 2.5);
    expect(data.payments.single.amount, 100);
    expect(data.payments.single.waiting, 0);
  });

  testWidgets("the overview is in the chip's currency: the totals and every "
      'company', (tester) async {
    await openProjects(tester, seed: seedProjects());

    expect(find.text('Still owed'), findsOneWidget);
    expect(find.text('€692'), findsOneWidget);
    expect(find.text('Earned €5,283 · paid €4,591'), findsOneWidget);
    expect(find.text('November: 3.5 h · €151'), findsOneWidget);
    expect(
      find.text('Converted at the ECB rate of 27 Nov 2026: 1 € = 11 kr.'),
      findsOneWidget,
    );
    expect(find.text('€510 owed'), findsOneWidget);
    expect(find.text('€4,500 of €5,010 paid'), findsOneWidget);
    expect(find.text('14.5 h · €870'), findsOneWidget);
    expect(find.text('€370 left'), findsOneWidget);
    expect(find.text('€140 left'), findsOneWidget);
    expect(find.text('Paid in full: Website'), findsOneWidget);
    // Nordic AB is in kronor: 2,000 of 3,000 owed.
    expect(find.text('€182 owed'), findsOneWidget);
    expect(find.text('€91 of €273 paid'), findsOneWidget);
    expect(find.text('6 h · €273'), findsOneWidget);
    expect(find.text('€182 left'), findsOneWidget);
    expect(rich('kr'), findsOneWidget); // The rate.

    await pickCurrency(tester, 'SEK');
    expect(find.text('kr7,610'), findsOneWidget);
    expect(find.text('kr5,610 owed'), findsOneWidget);
    expect(find.text('kr49,500 of kr55,110 paid'), findsOneWidget);
    expect(find.text('14.5 h · kr9,570'), findsOneWidget);
    expect(find.text('kr4,070 left'), findsOneWidget);
    expect(find.text('kr2,000 owed'), findsOneWidget);
    expect(find.text('6 h · kr3,000'), findsOneWidget);
    expect(rich('€'), findsOneWidget);

    // So is a delete's question.
    await tapAndSettle(tester, projectMenu('App'));
    await tapAndSettle(tester, find.text('Delete'));
    expect(
      find.text(
        'This deletes its 4 lines of hours and its kr5,500 of the payment of '
        "15 Aug 2026, which becomes kr11,000. It can't be undone.",
      ),
      findsOneWidget,
    );
  });

  testWidgets("a company's page is all in the currency picked on its chip", (
    tester,
  ) async {
    await openProjects(
      tester,
      seed: seedProjects(
        nordic: false,
        charts: {
          const ProjectsScope.company(1): [ProjectsChartKind.perYear],
        },
      ),
      location: '/projects/companies/1',
    );
    expect(find.text('€510'), findsOneWidget);
    // Nothing to convert, so no rate is asked for.
    expect(rich('Converted at'), findsNothing);

    await pickCurrency(tester, 'SEK');
    const rate = 'Converted at the ECB rate of 27 Nov 2026: 1 € = 11 kr.';
    expect(find.text(rate), findsOneWidget);
    expect(find.text('kr5,610'), findsOneWidget);
    expect(find.text('kr49,500 of kr55,110 paid'), findsOneWidget);
    expect(
      find.text('From 10 Jan 2026 · fixed price kr44,000'),
      findsOneWidget,
    );
    expect(find.text('From 1 Feb 2026 · 14.5 h · kr9,570'), findsOneWidget);
    expect(find.text('kr4,070 left'), findsOneWidget);
    // Its charts too.
    expect(find.text('2026 so far'), findsOneWidget);
    expect(find.text('kr55,110'), findsOneWidget);
    expect(rich('paid kr49,500'), findsOneWidget);
    // Only the rate is in euros.
    expect(rich('€'), findsOneWidget);

    await tapAndSettle(tester, tab('Hours'));
    expect(find.text(rate), findsOneWidget);
    expect(find.text('1.5 h · kr660'), findsOneWidget);
    expect(find.text('kr660'), findsOneWidget);
    expect(rich('€'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Hours options').first);
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('20 Nov 2026 · Backups · 1.5 h · kr660'), findsOneWidget);
    await tapAndSettle(tester, find.text('Cancel'));

    await tapAndSettle(tester, tab('Payments'));
    expect(find.text(rate), findsOneWidget);
    expect(find.text('kr33,000'), findsNWidgets(2));
    expect(
      find.text('Website\u00A0kr11,000 · App\u00A0kr5,500'),
      findsOneWidget,
    );
    expect(rich('€'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Payment options').first);
    await tapAndSettle(tester, find.text('Delete'));
    expect(
      find.text(
        '15 Aug 2026 · kr16,500 · Website\u00A0kr11,000 · App\u00A0kr5,500',
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Cancel'));

    // Archiving names the payment it shares the same way.
    await tapAndSettle(tester, tab('Projects'));
    await tapAndSettle(tester, projectMenu('Website'));
    await tapAndSettle(tester, find.text('Archive'));
    expect(rich('That includes the kr16,500 payment'), findsOneWidget);
    await tapAndSettle(tester, find.text('Archive'));
    await tapAndSettle(tester, find.text('Archived · 1'));
    expect(find.text('kr44,000 · archived 28 Nov 2026'), findsOneWidget);
  });

  testWidgets("a project's page is in it too, the forms in the company's own", (
    tester,
  ) async {
    final app = await openProjects(
      tester,
      seed: seedProjects(
        charts: {
          const ProjectsScope.project(2): [ProjectsChartKind.perYear],
        },
      ),
      location: '/projects/companies/1/projects/2',
    );

    await pickCurrency(tester, 'SEK');
    expect(find.text('Acme · kr660/h · from 1 Feb 2026'), findsOneWidget);
    // Its price, on the card and in the chart.
    expect(find.text('kr9,570'), findsNWidgets(2));
    expect(rich('14.5 h · kr5,500 paid · kr4,070 left'), findsOneWidget);
    expect(find.text('2.5 h · kr1,650'), findsOneWidget);
    expect(find.text('kr1,650'), findsOneWidget);
    expect(rich('€'), findsOneWidget); // The rate.

    // What's typed is in the company's currency.
    await tapAndSettle(tester, find.text('Log hours'));
    expect(find.text('Acme · €60/h'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '2');
    await tester.pump();
    expect(find.text('2 h × €60/h = €120'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), 'Icons');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('2 h · kr1,320'), findsOneWidget);

    // Back on its company's page, and on the overview: the same currency.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('SEK'), findsOneWidget);
    expect(find.text('kr6,930'), findsOneWidget);
    await tapAndSettle(tester, tab('Payments'));
    await tapAndSettle(tester, find.text('Add payment'));
    expect(find.text('Amount (€)'), findsOneWidget);
    expect(choiceText(tester, 'App'), '€490 left');
    await tester.enterText(find.byType(TextFormField), '100');
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('28 Nov 2026'), findsOneWidget);
    expect(find.text('kr1,100'), findsNWidgets(2));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('SEK'), findsOneWidget);
    expect(find.text('kr5,830 owed'), findsOneWidget);

    // Saved as typed.
    final data = await tester.runAsync(
      () => ProjectsRepository(app.database).data(),
    );
    expect(data!.payments.map((payment) => payment.amount), contains(100));
    expect(data.settings?.currency, FinanceCurrency.sek);
  });

  testWidgets('a name that does not fit next to the chip takes two smaller '
      'lines, not cut', (tester) async {
    // A phone's width; the test font's letters are as wide as they're high.
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const long = 'Portal and shop';
    await pumpApp(
      tester,
      home: const ['projects'],
      seed: (db) async {
        final repository = ProjectsRepository(db);
        final acme = (await repository.saveCompany(company('Acme'))).id!;
        await repository.saveProject(hourly(acme, long, '2026-02-01', 60));
      },
      location: '/projects/companies/1',
    );
    Finder title(String name) =>
        find.descendant(of: find.byType(AppBar), matching: find.text(name));
    double size(String name) =>
        tester.renderObject<RenderParagraph>(title(name)).text.style!.fontSize!;
    expect(size('Acme'), 22);

    await tapAndSettle(tester, find.text(long));
    expect(size(long), 16);
    final paragraph = tester.renderObject<RenderParagraph>(title(long));
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(paragraph.size.height, greaterThan(32));
    expect(tester.getSize(find.byType(AppBar)).height, 56);
    expect(tester.takeException(), isNull);
  });

  testWidgets('while the ECB rate is missing, the amounts are as typed', (
    tester,
  ) async {
    var down = true;
    await openProjects(
      tester,
      seed: seedProjects(
        currency: FinanceCurrency.sek,
        charts: {
          const ProjectsScope.company(1): [ProjectsChartKind.perYear],
        },
      ),
      rates: MockClient(
        (request) async =>
            down ? http.Response('', 500) : http.Response(ecbAnswer, 200),
      ),
    );

    expect(rich("Couldn't fetch today's ECB rate"), findsOneWidget);
    expect(find.text('Still owed'), findsNothing);
    expect(find.text('€510 owed'), findsOneWidget);
    expect(find.text('kr2,000 owed'), findsOneWidget);

    await tapAndSettle(tester, find.text('Acme'));
    expect(rich("Couldn't fetch today's ECB rate"), findsOneWidget);
    expect(find.text('SEK'), findsOneWidget);
    expect(find.text('€510'), findsOneWidget);
    expect(find.text('€370 left'), findsOneWidget);
    // Its charts are in what its amounts are in.
    expect(find.text('€5,010'), findsOneWidget);
    await tapAndSettle(tester, find.text('App'));
    expect(rich("Couldn't fetch today's ECB rate"), findsOneWidget);
    expect(find.text('Acme · €60/h · from 1 Feb 2026'), findsOneWidget);

    // Once it's here, everything changes.
    down = false;
    await tapAndSettle(tester, find.text('Try again'));
    expect(rich("Couldn't fetch"), findsNothing);
    expect(find.text('Acme · kr660/h · from 1 Feb 2026'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('kr5,610'), findsOneWidget);
    expect(find.text('kr55,110'), findsOneWidget);
  });

  testWidgets("a company's tabs: projects in start order, hours and payments "
      'by month', (tester) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1',
    );

    expect(find.text('Projects · 3'), findsOneWidget);
    expect(find.text('From 10 Jan 2026 · fixed price €4,000'), findsOneWidget);
    expect(find.text('Paid in full'), findsOneWidget);
    expect(find.text('From 1 Feb 2026 · 14.5 h · €870'), findsOneWidget);
    expect(find.text('€370 left'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Website')).dy,
      lessThan(tester.getTopLeft(find.text('App')).dy),
    );

    await tapAndSettle(tester, tab('Hours'));
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('1.5 h · €60'), findsOneWidget);
    expect(find.text('20 Nov · Support'), findsOneWidget);
    expect(find.text('July 2026'), findsOneWidget);
    expect(find.text('Fixes'), findsOneWidget);

    await tapAndSettle(tester, tab('Payments'));
    expect(find.text('August 2026'), findsOneWidget);
    expect(find.text('15 Aug 2026'), findsOneWidget);
    expect(find.text('March 2026'), findsOneWidget);
    expect(find.text('€3,000'), findsNWidgets(2));
    // Each payment names its projects, with their parts when it's shared.
    expect(find.text('Website'), findsOneWidget);
    expect(find.text('Website\u00A0€1,000 · App\u00A0€500'), findsOneWidget);
  });

  testWidgets("a project's page: its billing, what's paid and its hours", (
    tester,
  ) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1/projects/2',
    );

    expect(find.text('Acme · €60/h · from 1 Feb 2026'), findsOneWidget);
    expect(find.text('€870'), findsOneWidget);
    expect(rich('14.5 h · €500 paid · €370 left'), findsOneWidget);
    expect(find.text('Hours · 4'), findsOneWidget);
    expect(find.text('March 2026'), findsOneWidget);
    expect(find.text('5 Mar'), findsOneWidget);

    // A project's page offers no paid per month nor hours by project.
    await tapAndSettle(tester, find.text('Add chart'));
    expect(find.text('Earned and paid'), findsOneWidget);
    expect(find.text('Paid per month'), findsNothing);
    expect(find.text('Hours by project'), findsNothing);
    await tapAndSettle(tester, find.text('Hours per month'));
    expect(find.text('Charts'), findsOneWidget);
    expect(rich('Since Feb 2026'), findsOneWidget);
  });

  testWidgets('a payment goes to the oldest projects that owe by itself, and '
      'says so before it is saved', (tester) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1/payments/new',
    );

    expect(
      find.text('Goes to the oldest first. Tap to choose yourself.'),
      findsOneWidget,
    );
    // Website is paid in full, so it isn't offered.
    expect(choice('Website'), findsNothing);
    expect(choiceText(tester, 'App'), '€370 left');
    expect(choiceText(tester, 'Support'), '€140 left');
    expect(placeOf(tester, 'App'), isNull);

    await tester.enterText(find.byType(TextFormField), '300');
    await tester.pumpAndSettle();
    expect(choiceText(tester, 'App'), '€300 · €70 left');
    expect(placeOf(tester, 'App'), '1');
    expect(isTicked(tester, 'App'), isFalse);
    expect(choiceText(tester, 'Support'), '€140 left');
    expect(placeOf(tester, 'Support'), isNull);

    // More than everything owed stays on the last one it reaches.
    await tester.enterText(find.byType(TextFormField), '1000');
    await tester.pumpAndSettle();
    expect(choiceText(tester, 'App'), '€370 · now paid in full');
    expect(choiceText(tester, 'Support'), '€630 · €490 paid ahead');
    expect(placeOf(tester, 'Support'), '2');

    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('App\u00A0€370 · Support\u00A0€630'), findsOneWidget);
    await tapAndSettle(tester, tab('Projects'));
    expect(
      find.text('€5,010 of €5,010 paid · €490 paid ahead'),
      findsOneWidget,
    );
    expect(find.text('€490 paid ahead'), findsOneWidget);
    await tapAndSettle(tester, find.text('Support'));
    expect(rich('3.5 h · €490 paid ahead'), findsOneWidget);
  });

  testWidgets('a payment goes first to the projects ticked, in that order; '
      'its row names them', (tester) async {
    final app = await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1/payments/new',
    );

    // More than Support has left: the rest goes to the oldest by itself.
    await tester.enterText(find.byType(TextFormField), '300');
    await tester.pumpAndSettle();
    await tapAndSettle(tester, choice('Support'));
    expect(find.text('Support first, the rest to the oldest.'), findsOneWidget);
    expect(choiceText(tester, 'Support'), '€140 · now paid in full');
    expect(placeOf(tester, 'Support'), '1');
    expect(isTicked(tester, 'Support'), isTrue);
    expect(choiceText(tester, 'App'), '€160 · €210 left');
    expect(placeOf(tester, 'App'), '2');
    expect(isTicked(tester, 'App'), isFalse);

    await tapAndSettle(tester, choice('App'));
    expect(
      find.text('Support and App first, the rest to the oldest.'),
      findsOneWidget,
    );
    expect(choiceText(tester, 'App'), '€160 · €210 left');
    expect(isTicked(tester, 'App'), isTrue);

    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('Support\u00A0€140 · App\u00A0€160'), findsOneWidget);

    await tapAndSettle(tester, tab('Projects'));
    expect(find.text('Paid in full'), findsNWidgets(2));
    expect(find.text('€210 left'), findsOneWidget);

    final data = await tester.runAsync(
      () => ProjectsRepository(app.database).data(),
    );
    expect(data!.payments.last.projects, const [
      PaymentProject(projectId: 3, amount: 140),
      PaymentProject(projectId: 2, amount: 160),
    ]);
  });

  testWidgets('when nothing is owed, a payment is paid ahead on the newest, '
      'or on the project ticked', (tester) async {
    await openProjects(
      tester,
      seed: (db) async {
        await seedProjects()(db);
        await ProjectsRepository(
          db,
        ).savePayment(payment(1, '2026-11-20', 510, parts: {2: 370, 3: 140}));
        // Costs nothing yet.
        await ProjectsRepository(db)
            .saveProject(hourly(1, 'Maintenance', '2026-11-25', 50));
      },
      location: '/projects/companies/1/payments/new',
    );

    expect(
      find.text(
        'Nothing is owed, so the newest is paid ahead. Tap to choose '
        'yourself.',
      ),
      findsOneWidget,
    );
    expect(choiceText(tester, 'Website'), 'Paid in full');
    expect(choiceText(tester, 'Maintenance'), 'No hours yet');
    await tester.enterText(find.byType(TextFormField), '250');
    await tester.pumpAndSettle();
    expect(choiceText(tester, 'Maintenance'), '€250 · €250 paid ahead');

    await tapAndSettle(tester, choice('App'));
    expect(find.text('Nothing is owed, so App is paid ahead.'), findsOneWidget);
    expect(choiceText(tester, 'App'), '€250 · €250 paid ahead');
    expect(choiceText(tester, 'Maintenance'), 'No hours yet');
    expect(canTap(tester, 'Maintenance'), isFalse);
  });

  testWidgets('once a payment is used up no other project can be ticked, only '
      'the ticked ones unticked', (tester) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1/payments/new',
    );

    await tester.enterText(find.byType(TextFormField), '100');
    await tester.pumpAndSettle();
    await tapAndSettle(tester, choice('Support'));
    expect(choiceText(tester, 'Support'), '€100 · €40 left');
    expect(canTap(tester, 'App'), isFalse);
    await tapAndSettle(tester, choice('App'));
    expect(choiceText(tester, 'App'), '€370 left');

    // Unticked, it goes to the oldest again, and any can be ticked.
    await tapAndSettle(tester, choice('Support'));
    expect(choiceText(tester, 'Support'), '€140 left');
    expect(choiceText(tester, 'App'), '€100 · €270 left');
    expect(canTap(tester, 'Support'), isTrue);
    await tapAndSettle(tester, choice('App'));
    expect(choiceText(tester, 'App'), '€100 · €270 left');
    expect(canTap(tester, 'Support'), isFalse);
  });

  testWidgets('projects can be ticked before the amount; one the payment '
      "doesn't reach isn't saved", (tester) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1/payments/new',
    );

    await tapAndSettle(tester, choice('Support'));
    await tapAndSettle(tester, choice('App'));
    expect(choiceText(tester, 'Support'), '€140 left');
    await tester.enterText(find.byType(TextFormField), '140');
    await tester.pumpAndSettle();
    expect(choiceText(tester, 'Support'), '€140 · now paid in full');
    expect(choiceText(tester, 'App'), 'Nothing left for it');

    await tapAndSettle(tester, find.text('Save'));
    // It's all for Support, so its part isn't repeated.
    expect(find.text('Support'), findsOneWidget);
  });

  testWidgets('leaving a payment with a project ticked asks first', (
    tester,
  ) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1/payments/new',
    );

    await tapAndSettle(tester, choice('Support'));
    await tapAndSettle(tester, find.byType(CloseButton));
    expect(find.text('Discard changes?'), findsOneWidget);
  });

  testWidgets('an edited payment has its projects ticked, and can go to '
      'others', (tester) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1/payments/1',
    );

    expect(choiceText(tester, 'Website'), '€3,000 · now paid in full');
    expect(isTicked(tester, 'Website'), isTrue);
    // What the other payment leaves on it.
    expect(choiceText(tester, 'App'), '€370 left');
    expect(canTap(tester, 'App'), isFalse);

    await tapAndSettle(tester, choice('Website'));
    await tapAndSettle(tester, choice('App'));
    await tapAndSettle(tester, choice('Support'));
    expect(choiceText(tester, 'App'), '€370 · now paid in full');
    expect(choiceText(tester, 'Support'), '€140 · now paid in full');
    expect(choiceText(tester, 'Website'), '€2,490 · €510 left');
    expect(placeOf(tester, 'Website'), '3');
    await tapAndSettle(tester, find.text('Save'));

    expect(
      find.text('App\u00A0€370 · Support\u00A0€140 · Website\u00A0€2,490'),
      findsOneWidget,
    );
  });

  testWidgets("a saved split stays until the payment's amount or projects "
      'change', (tester) async {
    await openProjects(
      tester,
      seed: (db) async {
        await seedProjects()(db);
        final repository = ProjectsRepository(db);
        await repository.savePayment(
          payment(1, '2026-11-20', 300, parts: {3: 140, 2: 160}),
        );
        // Support costs €200 more since then.
        await repository.saveHours(hours(3, '2026-11-27', 5, 'Migration'));
      },
      location: '/projects/companies/1/payments/4',
    );

    expect(choiceText(tester, 'Support'), '€140 · €200 left');
    expect(choiceText(tester, 'App'), '€160 · €210 left');

    // Another amount is split anew, in the same order.
    await tester.enterText(find.byType(TextFormField), '400');
    await tester.pumpAndSettle();
    expect(choiceText(tester, 'Support'), '€340 · now paid in full');
    expect(choiceText(tester, 'App'), '€60 · €310 left');

    // Back to the saved one, nothing has changed: closing asks nothing.
    await tester.enterText(find.byType(TextFormField), '300');
    await tester.pumpAndSettle();
    expect(choiceText(tester, 'Support'), '€140 · €200 left');
    await tapAndSettle(tester, find.byType(CloseButton));
    expect(find.text('Support\u00A0€140 · App\u00A0€160'), findsOneWidget);

    // Its delete question names them too.
    await tapAndSettle(tester, find.byTooltip('Payment options').first);
    await tapAndSettle(tester, find.text('Delete'));
    expect(
      find.text('20 Nov 2026 · €300 · Support\u00A0€140 · App\u00A0€160'),
      findsOneWidget,
    );
  });

  testWidgets('deleting a company asks, naming what goes with it', (
    tester,
  ) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1',
    );

    await tapAndSettle(tester, find.byTooltip('Company options'));
    await tapAndSettle(tester, find.text('Delete company'));
    expect(find.text('Delete Acme?'), findsOneWidget);
    expect(
      find.text(
        'This deletes its 3 projects, 6 lines of hours and 2 payments from '
        "this device. It can't be undone.",
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Delete'));

    expect(find.text('Acme'), findsNothing);
    expect(find.text('Nordic AB'), findsOneWidget);
  });

  testWidgets('deleting a project asks first, naming its hours and what was '
      'paid for it', (tester) async {
    await openProjects(tester, seed: seedProjects(nordic: false));

    await tapAndSettle(tester, find.byTooltip('Project options').first);
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('Delete App?'), findsOneWidget);
    expect(
      find.text(
        'This deletes its 4 lines of hours and its €500 of the payment of 15 '
        "Aug 2026, which becomes €1,000. It can't be undone.",
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Delete').last);
    expect(find.text('App'), findsNothing);
    expect(find.text('€4,000 of €4,140 paid'), findsOneWidget);

    // Website has a payment of its own, and part of the other.
    await tapAndSettle(tester, find.text('Acme'));
    await tapAndSettle(tester, projectMenu('Website'));
    await tapAndSettle(tester, find.text('Delete'));
    expect(
      find.text("This deletes its 2 payments, €4,000. It can't be undone."),
      findsOneWidget,
    );
  });

  testWidgets("a project's own payments go with it, and its part of a shared "
      'one', (tester) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1/projects/1',
    );

    await tapAndSettle(tester, find.byTooltip('Project options'));
    await tapAndSettle(tester, find.text('Delete project'));
    expect(
      find.text(
        'This deletes its 1 payment, €3,000. It also takes its €1,000 out of '
        "the payment of 15 Aug 2026, which becomes €500. It can't be undone.",
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Delete'));

    // Back on its company's page.
    expect(find.text('Projects · 2'), findsOneWidget);
    await tapAndSettle(tester, tab('Payments'));
    expect(find.text('App'), findsOneWidget);
    expect(find.text('€500'), findsNWidgets(2));
  });

  testWidgets('a project moved to another company says what moves with it', (
    tester,
  ) async {
    await openProjects(
      tester,
      seed: seedProjects(currency: FinanceCurrency.sek),
      location: '/projects/companies/1/projects/2/edit',
    );

    await tapAndSettle(tester, find.text('Acme'));
    await tapAndSettle(tester, find.text('Nordic AB').last);
    expect(
      find.text(
        'Its 4 lines of hours and the €500 paid for it move with it. The '
        'amounts become kr; nothing is converted.',
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Save'));
    expect(rich('14.5 h · kr500 paid · kr370 left'), findsOneWidget);
  });

  testWidgets('a project that is paid in full can be archived: it moves to '
      'the other side of a switch, still in the sums', (tester) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1',
    );
    expect(find.text('Projects · 3'), findsOneWidget);
    expect(rich('Archived'), findsNothing);

    // One that still owes can't be.
    await tapAndSettle(tester, projectMenu('App'));
    expect(find.text("Once it's paid in full"), findsOneWidget);
    await tapAndSettle(tester, find.text('Archive'));
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tapAndSettle(tester, projectMenu('Website'));
    expect(find.text("Once it's paid in full"), findsNothing);
    await tapAndSettle(tester, find.text('Archive'));
    expect(find.text('Archive Website?'), findsOneWidget);
    expect(
      find.text(
        "It stays in the charts and totals. While it's archived, its hours "
        "and payments can't be changed and no hours can be added.\n\n"
        'That includes the €1,500 payment it shares with App.',
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Archive'));

    expect(find.text('Open · 2'), findsOneWidget);
    expect(find.text('Archived · 1'), findsOneWidget);
    expect(find.text('Projects · 3'), findsNothing);
    expect(find.text('Website'), findsNothing);
    expect(find.text('App'), findsOneWidget);
    expect(find.text('€4,500 of €5,010 paid'), findsOneWidget);

    await tapAndSettle(tester, find.text('Archived · 1'));
    expect(find.text('App'), findsNothing);
    expect(find.text('€4,000 · archived 28 Nov 2026'), findsOneWidget);
    expect(find.text('€4,500 of €5,010 paid'), findsOneWidget);
    await tapAndSettle(tester, projectMenu('Website'));
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    await tapAndSettle(tester, find.text('Unarchive'));

    // The last one is open again, so there's no switch.
    expect(find.text('Projects · 3'), findsOneWidget);
    expect(find.text('From 10 Jan 2026 · fixed price €4,000'), findsOneWidget);
  });

  testWidgets("an archived project's hours and payments are locked, and say "
      'why', (tester) async {
    await openProjects(
      tester,
      seed: (db) async {
        await seedProjects()(db);
        final repository = ProjectsRepository(db);
        await repository.savePayment(
          payment(1, '2026-11-20', 140, parts: {3: 140}),
        );
        await repository.archiveProject(3, const LocalDate(2026, 11, 21));
      },
      location: '/projects/companies/1',
    );

    await tapAndSettle(tester, tab('Hours'));
    // Support has two lines, App four.
    expect(find.byType(RowLock), findsNWidgets(2));
    expect(find.byTooltip('Hours options'), findsNWidgets(4));
    await tapAndSettle(tester, find.byType(RowLock).first);
    // It stays long enough to be read.
    await tester.pump(const Duration(seconds: 3));
    expect(
      find.text("Support is archived, so its hours can't be changed"),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(
      find.text("Support is archived, so its hours can't be changed"),
      findsNothing,
    );

    await tapAndSettle(tester, tab('Payments'));
    expect(find.byType(RowLock), findsOneWidget);
    expect(find.byTooltip('Payment options'), findsNWidgets(2));
    expect(
      find.byTooltip("Support is archived, so this payment can't be changed"),
      findsOneWidget,
    );

    // The payment form doesn't offer it, nor does the hours one.
    await tapAndSettle(tester, find.text('Add payment'));
    expect(choice('App'), findsOneWidget);
    expect(choice('Support'), findsNothing);
    await tapAndSettle(tester, find.byType(CloseButton));
    await tapAndSettle(tester, tab('Hours'));
    await tapAndSettle(tester, find.text('Log hours'));
    await tapAndSettle(tester, find.text('App · Acme'));
    expect(find.text('Website · Acme'), findsWidgets);
    expect(find.text('Support · Acme'), findsNothing);
  });

  testWidgets("an archived project's page has its date, no Log hours, and only "
      'Unarchive', (tester) async {
    await openProjects(
      tester,
      seed: (db) async {
        await seedProjects()(db);
        final repository = ProjectsRepository(db);
        await repository.savePayment(
          payment(1, '2026-11-20', 140, parts: {3: 140}),
        );
        await repository.archiveProject(3, const LocalDate(2026, 11, 21));
      },
      location: '/projects/companies/1/projects/3',
    );

    expect(rich('3.5 h · Paid in full'), findsOneWidget);
    expect(find.text('Archived 21 Nov 2026'), findsOneWidget);
    expect(find.text('Log hours'), findsNothing);
    expect(find.byType(RowLock), findsNWidgets(2));
    // Its charts can still be arranged.
    expect(find.text('Add chart'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Project options'));
    expect(find.text('Edit project'), findsNothing);
    expect(find.text('Delete project'), findsNothing);
    await tapAndSettle(tester, find.text('Unarchive project'));
    expect(find.text('Archived 21 Nov 2026'), findsNothing);
    expect(find.text('Log hours'), findsOneWidget);
    expect(find.byType(RowLock), findsNothing);
  });

  testWidgets("the overview's card says how many are archived; the sums have "
      'them too', (tester) async {
    await openProjects(tester, seed: seedProjects(archived: {1: '2026-11-20'}));

    expect(find.text('€692'), findsOneWidget);
    expect(find.text('€4,500 of €5,010 paid'), findsOneWidget);
    expect(find.text('1 archived'), findsOneWidget);
    expect(rich('Paid in full'), findsNothing);
  });

  testWidgets('with every project archived there is nothing to log hours on '
      'or pay', (tester) async {
    await openProjects(
      tester,
      seed: (db) async {
        final repository = ProjectsRepository(db);
        await repository.saveCompany(company('Solo'));
        await repository.saveProject(fixed(1, 'Logo', '2026-05-01', 800));
        await repository.savePayment(
          payment(1, '2026-06-01', 800, parts: {1: 800}),
        );
        await repository.archiveProject(1, const LocalDate(2026, 6, 2));
      },
    );
    expect(find.text('Log hours'), findsNothing);

    await tapAndSettle(tester, find.text('Solo'));
    expect(find.text('Open · 0'), findsOneWidget);
    expect(rich('No open projects.'), findsOneWidget);
    expect(find.text('Add project'), findsOneWidget);
    await tapAndSettle(tester, tab('Hours'));
    expect(find.text('Log hours'), findsNothing);
    await tapAndSettle(tester, tab('Payments'));
    expect(find.text('Add payment'), findsNothing);
    expect(find.byType(RowLock), findsOneWidget);
  });

  for (final (what, path, message) in [
    ('its form', 'projects/1/edit', 'Unarchive it to change it.'),
    ('its hours', 'hours/7', 'Unarchive it to change its hours.'),
    (
      'new hours on it',
      'projects/1/hours/new',
      'Unarchive it to log hours on it.',
    ),
    (
      'a payment it shares',
      'payments/2',
      'Unarchive it to change this payment.',
    ),
  ]) {
    testWidgets('$what, opened directly, says that the project is archived', (
      tester,
    ) async {
      await openProjects(
        tester,
        seed: (db) async {
          await seedProjects(nordic: false)(db);
          final repository = ProjectsRepository(db);
          await repository.saveHours(hours(1, '2026-01-12', 2, 'Kick-off'));
          await repository.archiveProject(1, const LocalDate(2026, 11, 20));
        },
        location: '/projects/companies/1/$path',
      );

      expect(find.text('Website is archived'), findsOneWidget);
      expect(find.text(message), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      await tapAndSettle(tester, find.text('Open Website'));
      expect(find.text('Archived 20 Nov 2026'), findsOneWidget);
    });
  }

  testWidgets("Log hours on the overview is on the last hours' project", (
    tester,
  ) async {
    await openProjects(
      tester,
      seed: seedProjects(
        charts: {
          const ProjectsScope.overview(): [ProjectsChartKind.earnedAndPaid],
        },
      ),
    );
    expect(find.text('Charts'), findsOneWidget);
    expect(rich('€5,283 earned · €4,591 paid'), findsOneWidget);

    await tapAndSettle(tester, find.text('Log hours'));
    expect(find.text('Shop · Nordic AB'), findsOneWidget);
    expect(find.text('Nordic AB · kr500/h'), findsOneWidget);
  });
}
