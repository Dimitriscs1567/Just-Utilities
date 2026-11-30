import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_utilities/src/models/projects/projects_chart.dart';
import 'package:just_utilities/src/repositories/projects/projects_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:material_ui/material_ui.dart';

import '../support/projects_seed.dart';
import '../support/test_app.dart';

/// The ECB's answer: 11 kronor a euro.
final fx = MockClient(
  (request) async => http.Response(
    jsonEncode({
      'amount': 1.0,
      'base': 'EUR',
      'date': '2026-11-27',
      'rates': {'SEK': 11.0, 'USD': 1.05},
    }),
    200,
  ),
);

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Projects on home and open at [location], with [seed] stored.
Future<TestApp> openProjects(
  WidgetTester tester, {
  Future<void> Function(AppDatabase db)? seed,
  String location = '/projects',
}) => pumpApp(
  tester,
  home: const ['projects'],
  seed: seed,
  fx: fx,
  location: location,
  tall: true,
);

Finder rich(String text) => find.textContaining(text, findRichText: true);

/// A company page's tab.
Finder tab(String title) =>
    find.descendant(of: find.byType(TabBar), matching: find.text(title));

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

    // A new company opens, on its Projects tab.
    expect(find.text('Acme'), findsOneWidget);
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
    expect(find.text('It pays, in start order:'), findsOneWidget);
    expect(rich('Website: €100 · €25 left'), findsOneWidget);
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('28 Nov 2026'), findsOneWidget);
    expect(find.text('€100'), findsNWidgets(2));

    await tapAndSettle(tester, tab('Projects'));
    expect(find.text('Still owed · EUR'), findsOneWidget);
    expect(find.text('€25'), findsOneWidget);
    expect(find.text('€100 of €125 paid'), findsOneWidget);
    expect(find.text('€25 left'), findsOneWidget);

    final data = await tester.runAsync(
      () => ProjectsRepository(app.database).data(),
    );
    expect(data!.entries.single.hours, 2.5);
    expect(data.payments.single.amount, 100);
  });

  testWidgets("the overview adds up every company in the chip's currency", (
    tester,
  ) async {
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
    expect(find.text('kr2,000 owed'), findsOneWidget);
    expect(find.text('6 h · kr3,000'), findsOneWidget);

    await tapAndSettle(tester, find.text('EUR'));
    await tapAndSettle(tester, find.text('SEK (kr)'));
    expect(find.text('kr7,610'), findsOneWidget);
    // A company keeps its own currency.
    expect(find.text('€510 owed'), findsOneWidget);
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

  testWidgets('a payment shows what it pays, in start order', (tester) async {
    await openProjects(
      tester,
      seed: seedProjects(),
      location: '/projects/companies/1/payments/new',
    );

    await tester.enterText(find.byType(TextFormField), '1000');
    await tester.pumpAndSettle();
    expect(rich('App: €370 · now paid in full'), findsOneWidget);
    expect(rich('Support: €140 · now paid in full'), findsOneWidget);
    expect(find.text('€490 paid ahead, for the next hours'), findsOneWidget);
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

  testWidgets('a project row has Edit and Delete; deleting asks first', (
    tester,
  ) async {
    await openProjects(tester, seed: seedProjects(nordic: false));

    await tapAndSettle(tester, find.byTooltip('Project options').first);
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('Delete App?'), findsOneWidget);
    expect(
      find.text(
        "This deletes its 4 lines of hours. Acme's payments then fill its "
        'other projects.',
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Delete').last);
    expect(find.text('App'), findsNothing);
    // Without App, the €500 it had goes to Support (€140), €360 ahead.
    expect(find.text('€360 paid ahead'), findsOneWidget);
  });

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
