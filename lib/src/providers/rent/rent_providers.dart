import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/rent/rent.dart';
import '../../models/rent/rent_change.dart';
import '../../models/rent/rent_chart.dart';
import '../../models/rent/rent_math.dart';
import '../../models/rent/rent_payment.dart';
import '../../models/rent/rent_settings.dart';
import '../../models/shared/finance_currency.dart';
import '../../models/shared/shown_money.dart';
import '../../repositories/rent/rent_repository.dart';
import '../shared/database_provider.dart';
import '../shared/exchange_rates_providers.dart';
import '../shared/shown_money_provider.dart';
import '../shared/today_providers.dart';

final rentRepositoryProvider = Provider<RentRepository>(
  (ref) => RentRepository(ref.watch(databaseProvider)),
);

/// Every rent, in the order they were added.
final rentsProvider = StreamProvider<List<Rent>>(
  (ref) => ref.watch(rentRepositoryProvider).watchRents(),
);

/// Every rent change, by month.
final rentChangesProvider = StreamProvider<List<RentChange>>(
  (ref) => ref.watch(rentRepositoryProvider).watchChanges(),
);

/// Every payment, by date.
final rentPaymentsProvider = StreamProvider<List<RentPayment>>(
  (ref) => ref.watch(rentRepositoryProvider).watchPayments(),
);

/// A screen's charts, in order.
final rentChartsProvider = StreamProvider.family<List<RentChart>, RentScope>(
  (ref, scope) => ref.watch(rentRepositoryProvider).watchCharts(scope),
);

/// Every screen's charts.
final allRentChartsProvider = StreamProvider<Map<RentScope, List<RentChart>>>(
  (ref) => ref.watch(rentRepositoryProvider).watchAllCharts(),
);

/// The currency the user picked on the chip; null until they pick one.
final rentSettingsProvider = StreamProvider<RentSettings?>(
  (ref) => ref.watch(rentRepositoryProvider).watchSettings(),
);

/// The currency Rent's pages show every amount in: the one picked on the
/// chip, until then the currency of the rent with the latest payment (else
/// the first rent's), else EUR.
final rentCurrencyProvider = Provider<FinanceCurrency>((ref) {
  final picked = ref.watch(rentSettingsProvider).value?.currency;
  if (picked != null) return picked;
  final rents = ref.watch(rentsProvider).value ?? const [];
  final payments = ref.watch(rentPaymentsProvider).value ?? const [];
  RentPayment? latest;
  for (final payment in payments) {
    if (latest == null || (payment.id ?? 0) > (latest.id ?? 0)) {
      latest = payment;
    }
  }
  final rentId = latest?.rentId;
  return rents.where((rent) => rent.id == rentId).firstOrNull?.currency ??
      rents.firstOrNull?.currency ??
      FinanceCurrency.eur;
});

/// Whether some rent isn't in the picked currency, so Rent needs today's
/// ECB rate.
final rentNeedRatesProvider = Provider<bool>((ref) {
  final currency = ref.watch(rentCurrencyProvider);
  final rents = ref.watch(rentsProvider).value ?? const [];
  return rents.any((rent) => rent.currency != currency);
});

/// How the pages show the money of a rent whose currency is the one given:
/// in the picked one.
final rentMoneyProvider = Provider.family<ShownMoney, FinanceCurrency>(
  (ref, own) => ref.watch(
    shownMoneyProvider((own: own, picked: ref.watch(rentCurrencyProvider))),
  ),
);

/// Rent's rents with their changes and payments, their status today, and
/// the overview's figures in the picked currency; null while they load.
final rentFiguresProvider = Provider<RentFigures?>((ref) {
  final rents = ref.watch(rentsProvider).value;
  final changes = ref.watch(rentChangesProvider).value;
  final payments = ref.watch(rentPaymentsProvider).value;
  final settings = ref.watch(rentSettingsProvider);
  final rates = ref.watch(fxRatesProvider);
  if (rents == null ||
      changes == null ||
      payments == null ||
      settings.isLoading ||
      (rates.isLoading && !rates.hasValue)) {
    return null;
  }
  return RentFigures(
    currency: ref.watch(rentCurrencyProvider),
    today: ref.watch(todayProvider),
    work: rentsWork(rents: rents, changes: changes, payments: payments),
    rates: rates.value,
  );
});

/// What [scope]'s charts draw, in the picked currency. Null while the
/// figures load, for a rent that isn't here, and for the overview while a
/// rate is missing; a rent's stay in its own currency until then, as the
/// rest of its page ([rentMoneyProvider]).
final rentSeriesProvider = Provider.family<RentSeries?, RentScope>((
  ref,
  scope,
) {
  final figures = ref.watch(rentFiguresProvider);
  if (figures == null) return null;
  if (scope.rentId case final id?) {
    return switch (figures.workOf(id)) {
      final work? => RentSeries.ofRent(
        work,
        today: figures.today,
        factor: ref.watch(rentMoneyProvider(work.rent.currency)).factor,
      ),
      null => null,
    };
  }
  return figures.overviewSeries;
});
