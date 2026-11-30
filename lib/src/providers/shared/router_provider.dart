import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../services/routing/app_routes.dart';
import '../../ui/screens/not_found_screen.dart';
import 'home_providers.dart';
import 'utilities_providers.dart';

/// One router per ProviderScope (tests get a fresh one each), on
/// [appRoutes]. A utility's pages open only while it's on home; otherwise
/// its URLs lead home.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: appRoutes,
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
