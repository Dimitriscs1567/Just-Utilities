import 'package:go_router/go_router.dart';

import 'ui/stocks_screen.dart';

/// The Stocks utility's routes, nested under `/`.
final stocksRoute = GoRoute(
  path: 'stocks',
  builder: (context, state) => const StocksScreen(),
);
