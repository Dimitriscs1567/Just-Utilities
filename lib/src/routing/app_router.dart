import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../ui/home_screen.dart';
import '../ui/not_found_screen.dart';
import '../ui/settings_screen.dart';
import '../utilities/stocks/stocks_routes.dart';

/// One router per ProviderScope (tests get a fresh one each).
///
/// Every screen is nested under `/`, so going to a path builds the pages
/// above it too: back (Android button, browser, app bar) leads up the path,
/// and a web URL opened directly shows the same stack.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
        routes: [
          GoRoute(
            path: 'settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          stocksRoute,
        ],
      ),
    ],
    errorBuilder: (context, state) => NotFoundScreen(uri: state.uri),
  );
  ref.onDispose(router.dispose);
  return router;
});
