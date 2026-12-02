import 'package:go_router/go_router.dart';

import '../../models/cars/tyre_set.dart';
import '../../ui/screens/car_form_screen.dart';
import '../../ui/screens/car_km_form_screen.dart';
import '../../ui/screens/car_screen.dart';
import '../../ui/screens/cars_screen.dart';
import '../../ui/screens/fitting_form_screen.dart';
import '../../ui/screens/not_found_screen.dart';
import '../../ui/screens/tyre_form_screen.dart';

/// The Cars utility's routes, nested under `/`:
///
/// - `/cars` (the overview), `/cars/new` (Add car) and `/cars/km/new` (its
///   Add km);
/// - a car's page, `/cars/:carId`, with `edit`, `km/new`, `km/:kmId`,
///   `tyres/new` (`tyres/new/winter` for a kind), `tyres/:tyreId`,
///   `fittings/new` and `fittings/:fittingId` under it; under `tyres/…`
///   and `fittings/…` the page opens on its Tyres tab, so closing the form
///   leads back there.
///
/// Ids that aren't numbers show "Page not found".
final carsRoute = GoRoute(
  path: 'cars',
  builder: (context, state) => const CarsScreen(),
  routes: [
    GoRoute(path: 'new', builder: (context, state) => const CarFormScreen()),
    GoRoute(
      path: 'km/new',
      builder: (context, state) => const CarKmFormScreen(),
    ),
    GoRoute(
      path: ':carId',
      builder: (context, state) => switch (_id(state, 'carId')) {
        final id? => CarScreen(carId: id, initialTab: _tab(state)),
        null => NotFoundScreen(uri: state.uri),
      },
      routes: [
        GoRoute(
          path: 'edit',
          builder: (context, state) => switch (_id(state, 'carId')) {
            final id? => CarFormScreen(carId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'km/new',
          builder: (context, state) => switch (_id(state, 'carId')) {
            final id? => CarKmFormScreen(carId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'km/:kmId',
          builder: (context, state) => switch ((
            _id(state, 'carId'),
            _id(state, 'kmId'),
          )) {
            (final id?, final kmId?) => CarKmFormScreen(carId: id, kmId: kmId),
            _ => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'tyres/new',
          builder: (context, state) => switch (_id(state, 'carId')) {
            final id? => TyreFormScreen(carId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'tyres/new/:kind',
          builder: (context, state) => switch ((
            _id(state, 'carId'),
            TyreKind.values.asNameMap()[state.pathParameters['kind']],
          )) {
            (final id?, final kind?) => TyreFormScreen(carId: id, kind: kind),
            _ => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'tyres/:tyreId',
          builder: (context, state) =>
              switch ((_id(state, 'carId'), _id(state, 'tyreId'))) {
                (final id?, final tyreId?) => TyreFormScreen(
                  carId: id,
                  tyreId: tyreId,
                ),
                _ => NotFoundScreen(uri: state.uri),
              },
        ),
        GoRoute(
          path: 'fittings/new',
          builder: (context, state) => switch (_id(state, 'carId')) {
            final id? => FittingFormScreen(carId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'fittings/:fittingId',
          builder: (context, state) =>
              switch ((_id(state, 'carId'), _id(state, 'fittingId'))) {
                (final id?, final fittingId?) => FittingFormScreen(
                  carId: id,
                  fittingId: fittingId,
                ),
                _ => NotFoundScreen(uri: state.uri),
              },
        ),
      ],
    ),
  ],
);

int? _id(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '');

/// The car page's tab for the path: Tyres under `…/:carId/tyres` and
/// `…/:carId/fittings`, else Kilometers.
CarTab _tab(GoRouterState state) {
  final segments = state.uri.pathSegments;
  final after = segments.length > 2 ? segments[2] : null;
  return switch (after) {
    'tyres' || 'fittings' => CarTab.tyres,
    _ => CarTab.km,
  };
}
