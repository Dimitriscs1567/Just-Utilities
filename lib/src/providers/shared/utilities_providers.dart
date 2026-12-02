import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/shared/utility.dart';
import '../../services/backup/backup_section.dart';
import '../cars/car_actions.dart';
import '../cars/cars_backup_section.dart';
import '../finances/finance_actions.dart';
import '../finances/finances_backup_section.dart';
import '../projects/project_actions.dart';
import '../projects/projects_backup_section.dart';
import '../rent/rent_actions.dart';
import '../rent/rent_backup_section.dart';
import '../stocks/price_refresh.dart';
import '../stocks/stock_actions.dart';
import '../stocks/stocks_backup_section.dart';
import 'ecb_rates.dart';

/// Every utility, in the order of the add screen.
final utilities = <Utility>[
  Utility(
    id: 'stocks',
    name: 'Stocks',
    description: 'Purchases, prices and profit',
    icon: Icons.show_chart,
    path: '/stocks',
    summary: stocksSummary,
    deleteData: (ref) => ref.read(stockActionsProvider).deleteEverything(),
  ),
  Utility(
    id: 'finances',
    name: 'Finances',
    description: 'Savings and salary, month by month',
    icon: Icons.savings_outlined,
    path: '/finances',
    summary: financesSummary,
    deleteData: (ref) => ref.read(financeActionsProvider).deleteEverything(),
  ),
  Utility(
    id: 'projects',
    name: 'Projects',
    description: 'Hours, rates and payments',
    icon: Icons.work_outline,
    path: '/projects',
    summary: projectsSummary,
    deleteData: (ref) => ref.read(projectActionsProvider).deleteEverything(),
  ),
  Utility(
    id: 'rent',
    name: 'Rent',
    description: 'Monthly rent and payments',
    icon: Icons.key_outlined,
    path: '/rent',
    summary: rentSummary,
    deleteData: (ref) => ref.read(rentActionsProvider).deleteEverything(),
  ),
  Utility(
    id: 'cars',
    name: 'Cars',
    description: 'Kilometers and tyres',
    icon: Icons.directions_car_outlined,
    path: '/cars',
    summary: carsSummary,
    deleteData: (ref) => ref.read(carActionsProvider).deleteEverything(),
  ),
];

/// [utilities], for the screens (tests add made-up ones).
final utilitiesProvider = Provider<List<Utility>>((ref) => utilities);

/// Providers the utilities start with the app; they stay alive for the
/// app's lifetime. Stocks fetches its prices once at every start; the ECB
/// rates are fetched when Finances, Projects or Rent needs them.
final startupProviders = <ProviderListenable<Object?>>[
  priceRefreshProvider,
  ecbRatesProvider,
];

/// Each utility's part of the backup (its stores), keyed by its utility's
/// [Utility.id].
final backupSectionsProvider = Provider<List<BackupSection>>(
  (ref) => [
    StocksBackupSection(ref),
    FinancesBackupSection(ref),
    ProjectsBackupSection(ref),
    RentBackupSection(ref),
    CarsBackupSection(ref),
  ],
);

/// What a backup holds now, for Settings: "1 stock", "18 purchases",
/// "82 balances", "5 projects", "2 rents", "1 car". Null while it loads.
final backupSummaryProvider = Provider<List<String>?>((ref) {
  final stocks = ref.watch(stocksBackupSummaryProvider);
  final finances = ref.watch(financesBackupSummaryProvider);
  final projects = ref.watch(projectsBackupSummaryProvider);
  final rent = ref.watch(rentBackupSummaryProvider);
  final cars = ref.watch(carsBackupSummaryProvider);
  if (stocks == null ||
      finances == null ||
      projects == null ||
      rent == null ||
      cars == null) {
    return null;
  }
  return [...stocks, ...finances, ...projects, ...rent, ...cars];
});
