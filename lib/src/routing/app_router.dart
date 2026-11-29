import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../ui/add_utilities_screen.dart';
import '../ui/home_screen.dart';
import '../ui/not_found_screen.dart';
import '../ui/settings_screen.dart';
import '../utilities/home_utilities.dart';
import '../utilities/stocks/stocks_routes.dart';
import '../utilities/utility.dart';

/// One router per ProviderScope (tests get a fresh one each).
///
/// Every screen is nested under `/`, so going to a path builds the pages
/// above it too: back (Android button, browser, app bar) leads up the path,
/// and a web URL opened directly shows the same stack. A utility's pages
/// open only while it's on home; otherwise its URLs lead home.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
        routes: [
          GoRoute(
            path: 'add',
            builder: (context, state) => const AddUtilitiesScreen(),
          ),
          GoRoute(
            path: 'settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          stocksRoute,
        ],
      ),
    ],
    redirect: (context, state) {
      final location = state.uri.path;
      final onHome = ref.read(homeUtilitiesProvider);
      final closed = ref
          .read(utilitiesProvider)
          .any(
            (utility) => utility.owns(location) && !onHome.contains(utility),
          );
      return closed ? '/' : null;
    },
    errorBuilder: (context, state) => NotFoundScreen(uri: state.uri),
  );
  ref.onDispose(router.dispose);
  return router;
});
