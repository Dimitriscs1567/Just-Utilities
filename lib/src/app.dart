import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers/shared/preferences_providers.dart';
import 'providers/shared/router_provider.dart';
import 'providers/shared/utilities_providers.dart';
import 'ui/theme/app_theme.dart';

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
