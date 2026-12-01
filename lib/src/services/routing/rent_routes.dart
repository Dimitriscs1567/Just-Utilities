import 'package:go_router/go_router.dart';

import '../../ui/screens/not_found_screen.dart';
import '../../ui/screens/rent_change_form_screen.dart';
import '../../ui/screens/rent_form_screen.dart';
import '../../ui/screens/rent_payment_form_screen.dart';
import '../../ui/screens/rent_screen.dart';
import '../../ui/screens/rents_screen.dart';

/// The Rent utility's routes, nested under `/`:
///
/// - `/rent` (the overview), `/rent/new` (Add rent) and
///   `/rent/payments/new` (its Add payment);
/// - a rent's page, `/rent/:rentId`, with `edit`, `payments/new`,
///   `payments/:paymentId`, `changes/new` and `changes/:changeId` under it;
///   under `payments/…` the page opens on its Payments tab, under
///   `changes/…` on its Rent tab, so closing the form leads back there.
///
/// Ids that aren't numbers show "Page not found".
final rentRoute = GoRoute(
  path: 'rent',
  builder: (context, state) => const RentsScreen(),
  routes: [
    GoRoute(path: 'new', builder: (context, state) => const RentFormScreen()),
    GoRoute(
      path: 'payments/new',
      builder: (context, state) => const RentPaymentFormScreen(),
    ),
    GoRoute(
      path: ':rentId',
      builder: (context, state) => switch (_id(state, 'rentId')) {
        final id? => RentScreen(rentId: id, initialTab: _tab(state)),
        null => NotFoundScreen(uri: state.uri),
      },
      routes: [
        GoRoute(
          path: 'edit',
          builder: (context, state) => switch (_id(state, 'rentId')) {
            final id? => RentFormScreen(rentId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'payments/new',
          builder: (context, state) => switch (_id(state, 'rentId')) {
            final id? => RentPaymentFormScreen(rentId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'payments/:paymentId',
          builder: (context, state) =>
              switch ((_id(state, 'rentId'), _id(state, 'paymentId'))) {
                (final id?, final paymentId?) => RentPaymentFormScreen(
                  rentId: id,
                  paymentId: paymentId,
                ),
                _ => NotFoundScreen(uri: state.uri),
              },
        ),
        GoRoute(
          path: 'changes/new',
          builder: (context, state) => switch (_id(state, 'rentId')) {
            final id? => RentChangeFormScreen(rentId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'changes/:changeId',
          builder: (context, state) =>
              switch ((_id(state, 'rentId'), _id(state, 'changeId'))) {
                (final id?, final changeId?) => RentChangeFormScreen(
                  rentId: id,
                  changeId: changeId,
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

/// The rent page's tab for the path: Payments under `…/:rentId/payments`,
/// Rent under `…/:rentId/changes`, else Months.
RentTab _tab(GoRouterState state) {
  final segments = state.uri.pathSegments;
  final after = segments.length > 2 ? segments[2] : null;
  return switch (after) {
    'payments' => RentTab.payments,
    'changes' => RentTab.rent,
    _ => RentTab.months,
  };
}
