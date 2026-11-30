import 'package:go_router/go_router.dart';

import '../../ui/screens/company_form_screen.dart';
import '../../ui/screens/company_screen.dart';
import '../../ui/screens/hours_form_screen.dart';
import '../../ui/screens/not_found_screen.dart';
import '../../ui/screens/payment_form_screen.dart';
import '../../ui/screens/project_form_screen.dart';
import '../../ui/screens/project_screen.dart';
import '../../ui/screens/projects_screen.dart';

/// The Projects utility's routes, nested under `/`:
///
/// - `/projects` (the overview) and `/projects/hours/new` (its Log hours);
/// - `/projects/companies/new` and, for a company,
///   `/projects/companies/:companyId` with `edit`, `projects/new`,
///   `hours/new`, `hours/:entryId`, `payments/new` and
///   `payments/:paymentId` under it; under `hours/…` the company's page
///   opens on its Hours tab, under `payments/…` on its Payments tab, so
///   closing the form leads back there;
/// - a project's page, `/projects/companies/:companyId/projects/:projectId`,
///   with `edit`, `hours/new` and `hours/:entryId` under it.
///
/// Ids that aren't numbers show "Page not found".
final projectsRoute = GoRoute(
  path: 'projects',
  builder: (context, state) => const ProjectsScreen(),
  routes: [
    GoRoute(
      path: 'hours/new',
      builder: (context, state) => const HoursFormScreen(),
    ),
    GoRoute(
      path: 'companies/new',
      builder: (context, state) => const CompanyFormScreen(),
    ),
    GoRoute(
      path: 'companies/:companyId',
      builder: (context, state) => switch (_id(state, 'companyId')) {
        final id? => CompanyScreen(companyId: id, initialTab: _tab(state)),
        null => NotFoundScreen(uri: state.uri),
      },
      routes: [
        GoRoute(
          path: 'edit',
          builder: (context, state) => switch (_id(state, 'companyId')) {
            final id? => CompanyFormScreen(companyId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'projects/new',
          builder: (context, state) => switch (_id(state, 'companyId')) {
            final id? => ProjectFormScreen(companyId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'hours/new',
          builder: (context, state) => switch (_id(state, 'companyId')) {
            final id? => HoursFormScreen(companyId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'hours/:entryId',
          builder: (context, state) =>
              switch ((_id(state, 'companyId'), _id(state, 'entryId'))) {
                (final id?, final entryId?) => HoursFormScreen(
                  companyId: id,
                  entryId: entryId,
                ),
                _ => NotFoundScreen(uri: state.uri),
              },
        ),
        GoRoute(
          path: 'payments/new',
          builder: (context, state) => switch (_id(state, 'companyId')) {
            final id? => PaymentFormScreen(companyId: id),
            null => NotFoundScreen(uri: state.uri),
          },
        ),
        GoRoute(
          path: 'payments/:paymentId',
          builder: (context, state) =>
              switch ((_id(state, 'companyId'), _id(state, 'paymentId'))) {
                (final id?, final paymentId?) => PaymentFormScreen(
                  companyId: id,
                  paymentId: paymentId,
                ),
                _ => NotFoundScreen(uri: state.uri),
              },
        ),
        GoRoute(
          path: 'projects/:projectId',
          builder: (context, state) => switch (_id(state, 'projectId')) {
            final id? => ProjectScreen(projectId: id),
            null => NotFoundScreen(uri: state.uri),
          },
          routes: [
            GoRoute(
              path: 'edit',
              builder: (context, state) => switch (_id(state, 'projectId')) {
                final id? => ProjectFormScreen(projectId: id),
                null => NotFoundScreen(uri: state.uri),
              },
            ),
            GoRoute(
              path: 'hours/new',
              builder: (context, state) => switch (_id(state, 'projectId')) {
                final id? => HoursFormScreen(projectId: id),
                null => NotFoundScreen(uri: state.uri),
              },
            ),
            GoRoute(
              path: 'hours/:entryId',
              builder: (context, state) =>
                  switch ((_id(state, 'projectId'), _id(state, 'entryId'))) {
                    (final id?, final entryId?) => HoursFormScreen(
                      projectId: id,
                      entryId: entryId,
                    ),
                    _ => NotFoundScreen(uri: state.uri),
                  },
            ),
          ],
        ),
      ],
    ),
  ],
);

int? _id(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '');

/// The company page's tab for the path: Hours under `…/:companyId/hours`,
/// Payments under `…/:companyId/payments`, else Projects.
CompanyTab _tab(GoRouterState state) {
  final segments = state.uri.pathSegments;
  final after = segments.length > 3 ? segments[3] : null;
  return switch (after) {
    'hours' => CompanyTab.hours,
    'payments' => CompanyTab.payments,
    _ => CompanyTab.projects,
  };
}
