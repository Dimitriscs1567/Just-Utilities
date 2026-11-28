import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/core/preferences.dart';
import 'package:just_utilities/src/routing/app_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

void main() {
  testWidgets('home lists the utilities; a tile opens it and back returns', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.text('Just Utilities'), findsOneWidget);
    await tester.tap(find.text('Stocks'));
    await tester.pumpAndSettle();
    expect(find.text('Your stocks will show here.'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Just Utilities'), findsOneWidget);
  });

  testWidgets('a path opened directly has home underneath it', (tester) async {
    await pumpApp(tester);

    appContainer(tester).read(routerProvider).go('/stocks');
    await tester.pumpAndSettle();
    expect(find.text('Your stocks will show here.'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Just Utilities'), findsOneWidget);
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
