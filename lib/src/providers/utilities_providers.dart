import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

import '../models/utility.dart';
import '../services/backup/backup_section.dart';
import 'finance_actions.dart';
import 'finances_backup_section.dart';
import 'finances_rates.dart';
import 'price_refresh.dart';
import 'stock_actions.dart';
import 'stocks_backup_section.dart';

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
];

/// [utilities], for the screens (tests add made-up ones).
final utilitiesProvider = Provider<List<Utility>>((ref) => utilities);

/// Providers the utilities start with the app; they stay alive for the
/// app's lifetime. Stocks fetches its prices once at every start; Finances
/// fetches the ECB rates when it needs them.
final startupProviders = <ProviderListenable<Object?>>[
  priceRefreshProvider,
  financesRatesProvider,
];

/// Each utility's part of the backup (its stores), keyed by its utility's
/// [Utility.id].
final backupSectionsProvider = Provider<List<BackupSection>>(
  (ref) => [StocksBackupSection(ref), FinancesBackupSection(ref)],
);

/// What a backup holds now, for Settings: "1 stock", "18 purchases",
/// "82 balances". Null while it loads.
final backupSummaryProvider = Provider<List<String>?>((ref) {
  final stocks = ref.watch(stocksBackupSummaryProvider);
  final finances = ref.watch(financesBackupSummaryProvider);
  if (stocks == null || finances == null) return null;
  return [...stocks, ...finances];
});
