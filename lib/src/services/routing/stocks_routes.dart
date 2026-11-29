import 'package:go_router/go_router.dart';

import '../../ui/screens/add_stock_screen.dart';
import '../../ui/screens/not_found_screen.dart';
import '../../ui/screens/projection_form_screen.dart';
import '../../ui/screens/purchase_form_screen.dart';
import '../../ui/screens/stock_screen.dart';
import '../../ui/screens/stocks_screen.dart';

/// The Stocks utility's routes, nested under `/`:
/// `/stocks`, `/stocks/add`, `/stocks/projections/new` and
/// `/stocks/projections/:id` (from the overview), `/stocks/:stockId`,
/// `/stocks/:stockId/purchases/new`, `/stocks/:stockId/purchases/:id`,
/// `/stocks/:stockId/projections/new` and `/stocks/:stockId/projections/:id`.
/// A projection opened from a stock's page has that page under it, so
/// closing it leads back there.
final stocksRoute = GoRoute(
  path: 'stocks',
  builder: (context, state) => const StocksScreen(),
  routes: [
    GoRoute(path: 'add', builder: (context, state) => const AddStockScreen()),
    ..._projectionRoutes(fromStock: false),
    GoRoute(
      path: ':stockId',
      builder: (context, state) => switch (_id(state, 'stockId')) {
        final id? => StockScreen(stockId: id),
        null => NotFoundScreen(uri: state.uri),
      },
      routes: [
        GoRoute(
          path: 'purchases/new',
          builder: (context, state) => switch (_id(state, 'stockId')) {
            final id? => PurchaseFormScreen(stockId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'purchases/:purchaseId',
          builder: (context, state) =>
              switch ((_id(state, 'stockId'), _id(state, 'purchaseId'))) {
                (final stockId?, final purchaseId?) => PurchaseFormScreen(
                  stockId: stockId,
                  purchaseId: purchaseId,
                ),
                _ => NotFoundScreen(uri: state.uri),
              },
        ),
        ..._projectionRoutes(fromStock: true),
      ],
    ),
  ],
);

/// The projection form's routes, under the overview or (with [fromStock])
/// under a stock's page, whose id must then be a number too.
List<GoRoute> _projectionRoutes({required bool fromStock}) {
  bool badStockId(GoRouterState state) =>
      fromStock && _id(state, 'stockId') == null;
  return [
    GoRoute(
      path: 'projections/new',
      builder: (context, state) => badStockId(state)
          ? NotFoundScreen(uri: state.uri)
          : ProjectionFormScreen(initialStockId: _id(state, 'stockId')),
    ),
    GoRoute(
      path: 'projections/:projectionId',
      builder: (context, state) => switch (_id(state, 'projectionId')) {
        final id? when !badStockId(state) => ProjectionFormScreen(
          projectionId: id,
        ),
        _ => NotFoundScreen(uri: state.uri),
      },
    ),
  ];
}

int? _id(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '');
