import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_utilities/src/models/finances/finance_chart.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/providers/shared/utilities_providers.dart';
import 'package:just_utilities/src/repositories/finances/finances_repository.dart';
import 'package:just_utilities/src/repositories/shared/home_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:material_ui/material_ui.dart';

import '../support/backup_seed.dart';
import '../support/fake_backup_files.dart';
import '../support/finances_seed.dart';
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

/// Finances on home and open, with [seed] stored.
Future<TestApp> openFinances(
  WidgetTester tester, {
  Future<void> Function(AppDatabase db)? seed,
  http.Client? rates,
}) => pumpApp(
  tester,
  home: const ['finances'],
  seed: seed,
  fx: rates,
  location: '/finances',
  tall: true,
);

Finder rich(String text) => find.textContaining(text, findRichText: true);

void main() {
  testWidgets('a balance added through the form shows on the Savings tab; a '
      'month takes one balance', (tester) async {
    await openFinances(tester);
    expect(find.text('Add your first balance'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add balance').first);
    expect(find.text('New balance'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    await tapAndSettle(tester, find.text('SEK'));
    await tester.enterText(find.byType(TextFormField).first, '41 000');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));

    expect(find.text('Balance · end of Nov 2026'), findsOneWidget);
    expect(find.text('kr41,000'), findsNWidgets(2));

    await tapAndSettle(tester, find.text('Add balance'));
    expect(
      find.text('November 2026 has a balance already; edit that one instead.'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('November 2026'));
    await tapAndSettle(tester, find.text('Oct'));
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.textContaining('has a balance already'), findsNothing);
    await tester.enterText(find.byType(TextFormField).first, '40000');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));

    expect(find.text('+kr1,000 in Nov'), findsOneWidget);
    expect(find.text('Balances · 2'), findsOneWidget);
  });

  testWidgets('the Savings tab adds up the months, one-offs left out', (
    tester,
  ) async {
    await openFinances(tester, seed: seedFinances());

    expect(find.text('Balance · end of May 2026'), findsOneWidget);
    expect(find.text('+kr18,000 in May'), findsOneWidget);
    // Jan and Mar saved 27 000 of the 61 000 paid in Dec and Feb.
    expect(
      rich('This year +kr45,000 · kr11,250 a month · 44.3% of net pay'),
      findsOneWidget,
    );
    expect(
      find.text('Since Nov 2025: +kr11,000 a month, one-offs left out'),
      findsOneWidget,
    );
    expect(find.text('Balances · 6'), findsOneWidget);
    expect(find.text('one-off'), findsOneWidget);
    expect(find.text('Bought a car'), findsOneWidget);
  });

  testWidgets('the Salary tab has net, gross and tax, weighted by gross', (
    tester,
  ) async {
    await openFinances(tester, seed: seedFinances());
    await tapAndSettle(tester, find.text('Salary'));

    expect(find.text('Salary · May 2026'), findsOneWidget);
    expect(find.text('kr44,000 gross · tax kr12,000 (27.3%)'), findsOneWidget);
    expect(
      find.text('This year kr125,000 net · kr170,000 gross · tax 26.5%'),
      findsOneWidget,
    );
    expect(
      find.text('Since Nov 2025: kr185,000 net · tax 26.0%'),
      findsOneWidget,
    );
    expect(find.text('Salaries · 6'), findsOneWidget);
    expect(find.text('Add salary'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add salary'));
    expect(find.text('New salary'), findsOneWidget);
    // The month after the latest salary.
    expect(find.text('June 2026'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '45603');
    await tester.enterText(fields.at(1), '63400');
    await tester.pump();
    expect(find.text('Tax kr17,797 · 28.1% of gross'), findsOneWidget);
    await tester.enterText(fields.at(1), '40000');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text("Gross can't be less than net"), findsOneWidget);
    await tester.enterText(fields.at(1), '63400');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));

    // Back on the Salary tab.
    expect(find.text('Salary · Jun 2026'), findsOneWidget);
    expect(find.text('Salaries · 7'), findsOneWidget);
  });

  testWidgets('charts are added like in Stocks, each tab its own kinds', (
    tester,
  ) async {
    final app = await openFinances(tester, seed: seedFinances());

    await tapAndSettle(tester, find.text('Add chart'));
    expect(find.text('Add a chart'), findsOneWidget);
    for (final title in [
      'Balance over time',
      'Savings per month',
      'Savings per year',
      'Share of net pay saved',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('Salary over time'), findsNothing);
    await tapAndSettle(tester, find.text('Savings per month'));

    expect(find.text('Charts'), findsOneWidget);
    expect(
      rich('Since Nov 2025  +kr55,000 · kr11,000 a month'),
      findsOneWidget,
    );
    final charts = await tester.runAsync(
      () =>
          FinancesRepository(app.database)
              .watchCharts(FinancesTab.savings)
              .first,
    );
    expect(
      [for (final chart in charts!) chart.kind],
      [FinanceChartKind.savingsPerMonth],
    );

    await tapAndSettle(tester, find.text('Salary'));
    await tapAndSettle(tester, find.text('Add chart'));
    expect(find.text('Salary over time'), findsOneWidget);
    expect(find.text('Tax % over time'), findsOneWidget);
    expect(find.text('Salary per year'), findsOneWidget);
    expect(find.text('Savings per month'), findsNothing);
    await tapAndSettle(tester, find.text('Salary per year'));
    expect(find.text('2026 so far'), findsOneWidget);
    expect(find.text('kr125,000 net'), findsOneWidget);
    expect(find.text('kr170,000 gross · tax 26.5% · 4 months'), findsOneWidget);
  });

  testWidgets("the share of net pay sets a month's savings against the "
      "previous month's salary", (tester) async {
    await openFinances(
      tester,
      seed: seedFinances(
        charts: {
          FinancesTab.savings: [FinanceChartKind.savingsPerYear],
        },
      ),
    );
    expect(find.text('kr11,250 a month · 44.3% of net pay'), findsOneWidget);
    expect(find.text('kr10,000 a month · 33.3% of net pay'), findsOneWidget);

    await tapAndSettle(tester, find.text('Edit').last);
    await tapAndSettle(tester, find.text('Add chart'));
    expect(
      find.text("Each month's savings as a % of the previous month's net pay"),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Share of net pay saved'));
    await tapAndSettle(tester, find.text('Done'));

    // Dec, Jan and Mar saved 37 000 of the 91 000 paid in Nov, Dec and Feb.
    expect(rich('Since Nov 2025  40.7% of net pay saved'), findsOneWidget);
    expect(
      find.text("Saved ÷ the previous month's net pay, one-offs left out"),
      findsOneWidget,
    );

    Future<void> pick(String period) async {
      await tapAndSettle(
        tester,
        find.byTooltip('Period of Share of net pay saved'),
      );
      await tapAndSettle(tester, find.text(period).last);
    }

    // January's savings need December's salary, from before the period.
    await pick('YTD');
    expect(rich('This year  44.3% of net pay saved'), findsOneWidget);
    await pick('1M');
    expect(
      find.text(
        "No month in this period has savings and the previous month's "
        'salary.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the chip shows the totals in EUR at the ECB rate', (
    tester,
  ) async {
    await openFinances(tester, seed: seedFinances(), rates: fx);
    expect(find.text('SEK'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Currency of the totals'));
    expect(find.text('Show totals in'), findsOneWidget);
    await tapAndSettle(tester, find.text('EUR (€)'));

    expect(find.text('EUR'), findsOneWidget);
    // 70 000 kr at 11 kr a euro: on the card and in May's row.
    expect(find.text('€6,364'), findsNWidgets(2));
    expect(
      find.text('Converted at the ECB rate of 27 Nov 2026: 1 € = 11 kr.'),
      findsOneWidget,
    );
    // The rows are in the chip's currency too, and so is a delete's
    // question.
    expect(find.text('kr70,000'), findsNothing);
    await tapAndSettle(tester, find.byTooltip('Balance options').first);
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('May 2026 · €6,364'), findsOneWidget);
    await tapAndSettle(tester, find.text('Cancel'));

    await tapAndSettle(tester, find.text('Salary'));
    // May: 32 000 kr net, 44 000 kr gross.
    expect(find.text('€2,909 net'), findsOneWidget);
    expect(find.text('€4,000 gross · 27.3%'), findsOneWidget);
    expect(find.text('kr32,000 net'), findsNothing);
  });

  testWidgets('while the ECB rate is missing, the rows show what was typed', (
    tester,
  ) async {
    await openFinances(
      tester,
      seed: seedFinances(
        balances: [
          balance('2026-04', 10000),
          balance('2026-05', 1000, currency: FinanceCurrency.eur),
        ],
        salaries: const [],
      ),
      rates: MockClient((request) async => http.Response('', 500)),
    );

    expect(
      find.textContaining("Couldn't fetch today's ECB rate"),
      findsOneWidget,
    );
    expect(find.text('kr10,000'), findsOneWidget);
    expect(find.text('€1,000'), findsOneWidget);
  });

  testWidgets('a balance is edited and deleted from its ⋮', (tester) async {
    await openFinances(tester, seed: seedFinances());

    await tapAndSettle(tester, find.byTooltip('Balance options').first);
    await tapAndSettle(tester, find.text('Edit'));
    expect(find.text('Edit balance'), findsOneWidget);
    expect(find.text('May 2026'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '72000');
    await tester.pump();
    expect(rich('+kr20,000 since Mar 2026'), findsOneWidget);
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('+kr20,000 in May'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Balance options').first);
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('Delete this balance?'), findsOneWidget);
    expect(find.text('May 2026 · kr72,000'), findsOneWidget);
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('Balance · end of Mar 2026'), findsOneWidget);
    expect(find.text('Balances · 5'), findsOneWidget);
  });

  testWidgets('other savings count in what a month saved, not in the '
      'balance; the card, the row and the delete dialog name them', (
    tester,
  ) async {
    await openFinances(tester, seed: seedFinances());

    await tapAndSettle(tester, find.text('Add balance'));
    // The month after the latest balance (May: kr70,000).
    expect(find.text('June 2026'), findsOneWidget);
    expect(
      find.text('Optional: saved elsewhere, like a fund; not in the balance'),
      findsOneWidget,
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '75000');
    await tester.pump();
    expect(rich('+kr5,000 since May 2026'), findsOneWidget);
    expect(rich('saved since'), findsNothing);
    await tester.enterText(fields.at(1), '.');
    await tester.pump();
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('Enter a number, like 3000'), findsOneWidget);
    await tester.enterText(fields.at(1), '3 000');
    await tester.pump();
    expect(rich('+kr8,000 saved since May 2026'), findsOneWidget);
    await tapAndSettle(tester, find.text('Save'));

    expect(find.text('Balance · end of Jun 2026'), findsOneWidget);
    expect(find.text('kr75,000'), findsNWidgets(2));
    expect(find.text('+kr8,000 in Jun · kr3,000 elsewhere'), findsOneWidget);
    // Jan +15 000, Mar +12 000, Apr–May +18 000, Jun +8 000. June has no
    // salary yet, but its savings are made from May's: Jan, Mar and Jun
    // saved 35 000 of the 93 000 paid in Dec, Feb and May.
    expect(
      rich('This year +kr53,000 · kr10,600 a month · 37.6% of net pay'),
      findsOneWidget,
    );
    expect(
      find.text('Since Nov 2025: +kr10,500 a month, one-offs left out'),
      findsOneWidget,
    );
    // The row: the balance and its other savings as typed, what the month
    // saved.
    expect(find.text('kr3,000 elsewhere'), findsOneWidget);
    expect(find.text('+kr8,000'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Balance options').first);
    await tapAndSettle(tester, find.text('Edit'));
    expect(find.text('3000'), findsOneWidget);
    await tapAndSettle(tester, find.text('One-off month'));
    // With other savings, the line under them says the month is left out.
    expect(
      rich('+kr8,000 saved since May 2026, left out of savings'),
      findsOneWidget,
    );
    expect(rich('+kr5,000 since May 2026, left out'), findsNothing);
    await tapAndSettle(tester, find.text('One-off month'));
    await tapAndSettle(tester, find.byTooltip('Close'));

    await tapAndSettle(tester, find.byTooltip('Balance options').first);
    await tapAndSettle(tester, find.text('Delete'));
    expect(
      find.text('June 2026 · kr75,000 · kr3,000 elsewhere'),
      findsOneWidget,
    );
  });

  testWidgets('removing Finances says what it deletes, then deletes it', (
    tester,
  ) async {
    final app = await pumpApp(
      tester,
      home: const ['finances'],
      seed: seedFinances(
        charts: {
          FinancesTab.salary: [FinanceChartKind.salaryOverTime],
        },
      ),
    );

    await tapAndSettle(tester, find.byTooltip('Finances options'));
    await tapAndSettle(tester, find.text('Remove from home'));
    expect(
      find.text(
        'This deletes 6 balances, 6 salaries and 1 chart from this device. '
        "It can't be undone; export a backup first to keep them.",
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Remove'));

    final data = (await tester.runAsync(
      () => FinancesRepository(app.database).data(),
    ))!;
    expect(data.balances, isEmpty);
    expect(data.salaries, isEmpty);
    expect(data.charts, isEmpty);
    expect(data.settings, isNull);
  });

  testWidgets('an import adds Finances and puts it on home', (tester) async {
    // Another device's sample balances and salaries, no currency picked.
    final file = (await tester.runAsync(
      () => backupFrom(seedFinances(currency: null)),
    ))!;
    final app = await pumpApp(
      tester,
      home: null,
      backupFiles: FakeBackupFiles(toPick: file),
      location: '/settings',
    );

    await tapAndSettle(tester, find.text('Import backup'));
    expect(find.text('•  6 balances, Nov 2025 – May 2026'), findsOneWidget);
    expect(find.text('•  6 salaries, Nov 2025 – May 2026'), findsOneWidget);
    await tapAndSettle(tester, find.text('Import'));
    expect(find.text('Imported 6 balances and 6 salaries'), findsOneWidget);
    expect(find.text('6 balances, 6 salaries'), findsOneWidget);

    final home = await tester.runAsync(
      () => HomeRepository(app.database).load(utilities),
    );
    expect([for (final utility in home!) utility.id], ['finances']);
  });
}
