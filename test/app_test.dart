import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/utility.dart';
import 'package:just_utilities/src/providers/shared/router_provider.dart';
import 'package:just_utilities/src/providers/shared/utilities_providers.dart';
import 'package:just_utilities/src/repositories/shared/app_preferences.dart';
import 'package:just_utilities/src/repositories/shared/home_repository.dart';
import 'package:just_utilities/src/repositories/stocks/price_cache.dart';
import 'package:just_utilities/src/repositories/stocks/stocks_repository.dart';
import 'package:just_utilities/src/services/migrations/migrations.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_yahoo.dart';
import 'support/stocks_seed.dart';
import 'support/test_app.dart';

/// The ids on home, as the database has them, in order.
Future<List<String>> homeIds(WidgetTester tester, TestApp app) async {
  final home = await tester.runAsync(
    () => HomeRepository(app.database).load([...utilities, notes]),
  );
  return [
    for (final (order, utility) in home!.indexed)
      if (utility.order == order) utility.id,
  ];
}

/// A made-up second utility, so home has tiles to move.
final notes = Utility(
  id: 'notes',
  name: 'Notes',
  description: 'Quick notes',
  icon: Icons.notes,
  path: '/notes',
  summary: (ref) async => const [],
  deleteData: (ref) async {},
);

final yahoo = FakeYahoo(prices: {'VUAA.DE': 129.28});

const emptyHome = 'Add the utilities you use.';

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a new install starts with only Add; ticked utilities are put '
      'on home in their order', (tester) async {
    final app = await pumpApp(
      tester,
      home: null,
      utilities: [...utilities, notes],
    );
    expect(find.text(emptyHome), findsOneWidget);
    expect(find.text('Stocks'), findsNothing);

    await tapAndSettle(tester, find.text('Add'));
    expect(find.text('Add utilities'), findsOneWidget);
    expect(find.text('Purchases, prices and profit'), findsOneWidget);
    expect(find.text('Add 1'), findsNothing);
    await tapAndSettle(tester, find.text('Notes'));
    await tapAndSettle(tester, find.text('Stocks'));
    await tapAndSettle(tester, find.text('Add 2'));

    expect(find.text('Just Utilities'), findsOneWidget);
    expect(find.text(emptyHome), findsNothing);
    expect(
      tester.getTopLeft(find.text('Stocks')).dx,
      lessThan(tester.getTopLeft(find.text('Notes')).dx),
    );
    expect(await homeIds(tester, app), ['stocks', 'notes']);
  });

  testWidgets('a tile opens its utility and back returns home', (tester) async {
    await pumpApp(tester);

    await tapAndSettle(tester, find.text('Stocks'));
    expect(find.text('Add your first stock'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Just Utilities'), findsOneWidget);
  });

  testWidgets("what is on home can't be ticked again, and Add stays", (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Add'), findsOneWidget);

    await tapAndSettle(tester, find.text('Add'));
    expect(find.text('On home'), findsOneWidget);
    expect(find.text('Every utility is on home.'), findsNothing);
    await tapAndSettle(tester, find.text('Stocks'));
    expect(find.text('Add 1'), findsNothing);
    expect(find.text('Add utilities'), findsOneWidget);

    await tapAndSettle(tester, find.text('Finances'));
    await tapAndSettle(tester, find.text('Projects'));
    await tapAndSettle(tester, find.text('Rent'));
    await tapAndSettle(tester, find.text('Cars'));
    await tapAndSettle(tester, find.text('Add 4'));
    expect(find.text('Finances'), findsOneWidget);
    expect(find.text('Projects'), findsOneWidget);
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('Cars'), findsOneWidget);
    await tapAndSettle(tester, find.text('Add'));
    expect(find.text('On home'), findsNWidgets(5));
    expect(find.text('Every utility is on home.'), findsOneWidget);
  });

  testWidgets('a path opened directly has home underneath it', (tester) async {
    await pumpApp(tester);

    appContainer(tester).read(routerProvider).go('/stocks');
    await tester.pumpAndSettle();
    expect(find.text('Add your first stock'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Just Utilities'), findsOneWidget);
  });

  testWidgets("a utility's pages lead home while it isn't on home", (
    tester,
  ) async {
    await pumpApp(tester, home: null);

    appContainer(tester).read(routerProvider).go('/stocks/1');
    await tester.pumpAndSettle();
    expect(find.text(emptyHome), findsOneWidget);
    expect(find.text('Add your first stock'), findsNothing);
  });

  testWidgets('tiles move left and right from their menu', (tester) async {
    final app = await pumpApp(
      tester,
      home: ['stocks', 'notes'],
      utilities: [...utilities, notes],
    );

    await tapAndSettle(tester, find.byTooltip('Notes options'));
    expect(find.text('Move right'), findsNothing);
    await tapAndSettle(tester, find.text('Move left'));

    expect(
      tester.getTopLeft(find.text('Notes')).dx,
      lessThan(tester.getTopLeft(find.text('Stocks')).dx),
    );
    expect(await homeIds(tester, app), ['notes', 'stocks']);

    await tapAndSettle(tester, find.byTooltip('Notes options'));
    expect(find.text('Move left'), findsNothing);
    await tapAndSettle(tester, find.text('Move right'));
    expect(await homeIds(tester, app), ['stocks', 'notes']);
  });

  testWidgets('removing a utility asks, then deletes what it keeps', (
    tester,
  ) async {
    final app = await pumpApp(tester, yahoo: yahoo.client, seed: seedVuaa());
    Future<void> openRemove() async {
      await tapAndSettle(tester, find.byTooltip('Stocks options'));
      expect(find.text('Move left'), findsNothing);
      await tapAndSettle(tester, find.text('Remove from home'));
    }

    await openRemove();
    expect(find.text('Remove Stocks?'), findsOneWidget);
    expect(
      find.text(
        'This deletes 1 stock and 18 purchases from this device. '
        "It can't be undone; export a backup first to keep them.",
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Cancel'));
    expect(find.text('Stocks'), findsOneWidget);

    await openRemove();
    await tapAndSettle(tester, find.widgetWithText(TextButton, 'Remove'));

    expect(find.text('Stocks'), findsNothing);
    expect(find.text(emptyHome), findsOneWidget);
    expect(await homeIds(tester, app), isEmpty);
    final (data, quotes) = (await tester.runAsync(
      () async => (
        await StocksRepository(app.database).data(),
        await PriceCache(app.database).watchQuotes().first,
      ),
    ))!;
    expect(data.stocks, isEmpty);
    expect(data.purchases, isEmpty);
    expect(quotes, isEmpty);
  });

  testWidgets('a utility with nothing saved is removed after the same '
      'question', (tester) async {
    await pumpApp(tester);

    await tapAndSettle(tester, find.byTooltip('Stocks options'));
    await tapAndSettle(tester, find.text('Remove from home'));
    expect(find.text('It has nothing saved on this device.'), findsOneWidget);
    await tapAndSettle(tester, find.widgetWithText(TextButton, 'Remove'));

    expect(find.text(emptyHome), findsOneWidget);
  });

  testWidgets('after the update, a utility that has data is on home', (
    tester,
  ) async {
    final app = await pumpApp(
      tester,
      home: null,
      seedVersion1: seedVuaa(),
      yahoo: yahoo.client,
    );

    expect(find.text('Stocks'), findsOneWidget);
    expect(await homeIds(tester, app), ['stocks']);
    expect(app.database.version, schemaVersion);
  });

  testWidgets('after the update, a device without data starts with an empty '
      'home', (tester) async {
    await pumpApp(tester, home: null, seedVersion1: (db) async {});

    expect(find.text(emptyHome), findsOneWidget);
  });

  testWidgets('an unknown path shows "Page not found" with a way home', (
    tester,
  ) async {
    await pumpApp(tester);

    appContainer(tester).read(routerProvider).go('/nowhere');
    await tester.pumpAndSettle();
    expect(find.text('Page not found'), findsOneWidget);

    await tester.tap(find.text('Go home'));
    await tester.pumpAndSettle();
    expect(find.text('Just Utilities'), findsOneWidget);
  });

  testWidgets('the theme picked in settings is used and saved', (tester) async {
    final preferences = (await pumpApp(tester)).preferences;
    ThemeMode appThemeMode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;
    expect(appThemeMode(), ThemeMode.system);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(appThemeMode(), ThemeMode.dark);
    expect(preferences.themeMode, ThemeMode.dark);
    expect((await AppPreferences.load()).themeMode, ThemeMode.dark);
  });

  testWidgets('the app starts with the saved theme', (tester) async {
    await pumpApp(tester, preferences: {'themeMode': 'light'});

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.light);
  });
}
