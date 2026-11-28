import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/preferences.dart';
import 'routing/app_router.dart';
import 'theme/app_theme.dart';
import 'utilities/utility.dart';

class JustUtilitiesApp extends ConsumerWidget {
  const JustUtilitiesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    for (final provider in startupProviders) {
      ref.listen(provider, (_, _) {});
    }
    return MaterialApp.router(
      title: 'Just Utilities',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
