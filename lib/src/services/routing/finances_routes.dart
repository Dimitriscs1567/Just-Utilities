import 'package:go_router/go_router.dart';

import '../../models/finances/finance_chart.dart';
import '../../ui/screens/balance_form_screen.dart';
import '../../ui/screens/finances_screen.dart';
import '../../ui/screens/not_found_screen.dart';
import '../../ui/screens/salary_form_screen.dart';

/// The Finances utility's routes, nested under `/`: `/finances`,
/// `/finances/balances/new`, `/finances/balances/:id`,
/// `/finances/salaries/new` and `/finances/salaries/:id`. Under a salary's
/// form Finances opens on its Salary tab, so closing the form leads back
/// there.
final financesRoute = GoRoute(
  path: 'finances',
  builder: (context, state) => FinancesScreen(
    initialTab: state.uri.path.startsWith('/finances/salaries')
        ? FinancesTab.salary
        : FinancesTab.savings,
  ),
  routes: [
    GoRoute(
      path: 'balances/new',
      builder: (context, state) => const BalanceFormScreen(),
    ),
    GoRoute(
      path: 'balances/:balanceId',
      builder: (context, state) => switch (_id(state, 'balanceId')) {
        final id? => BalanceFormScreen(balanceId: id),
        null => NotFoundScreen(uri: state.uri),
      },
    ),
    GoRoute(
      path: 'salaries/new',
      builder: (context, state) => const SalaryFormScreen(),
    ),
    GoRoute(
      path: 'salaries/:salaryId',
      builder: (context, state) => switch (_id(state, 'salaryId')) {
        final id? => SalaryFormScreen(salaryId: id),
        null => NotFoundScreen(uri: state.uri),
      },
    ),
  ],
);

int? _id(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '');
