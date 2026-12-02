import 'package:go_router/go_router.dart';

import '../../ui/screens/add_utilities_screen.dart';
import '../../ui/screens/home_screen.dart';
import '../../ui/screens/settings_screen.dart';
import 'cars_routes.dart';
import 'finances_routes.dart';
import 'projects_routes.dart';
import 'rent_routes.dart';
import 'stocks_routes.dart';

/// Every screen's route. Every screen is nested under `/`, so going to a
/// path builds the pages above it too: back (Android button, browser, app
/// bar) leads up the path, and a web URL opened directly shows the same
/// stack. A new utility adds its route here (nested under `/`).
final appRoutes = <RouteBase>[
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
      financesRoute,
      projectsRoute,
      rentRoute,
      carsRoute,
    ],
  ),
];
