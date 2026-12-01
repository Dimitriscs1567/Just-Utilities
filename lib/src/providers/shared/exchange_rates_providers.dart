import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shared/fx_rates.dart';
import '../../models/shared/local_date.dart';
import '../../repositories/shared/exchange_rates.dart';
import '../../services/prices/frankfurter.dart';
import 'database_provider.dart';

/// The ECB rates every utility converts with.
final exchangeRatesProvider = Provider<ExchangeRates>(
  (ref) => ExchangeRates(ref.watch(databaseProvider)),
);

final frankfurterProvider = Provider<Frankfurter>((ref) {
  final frankfurter = Frankfurter();
  ref.onDispose(frankfurter.close);
  return frankfurter;
});

/// The latest ECB rates; null until first fetched (they're fetched only
/// when something isn't in the currency it's shown in).
final fxRatesProvider = StreamProvider<FxRates?>(
  (ref) => ref.watch(exchangeRatesProvider).watch(),
);

/// The ECB rates of a date (or of the working day before it), fetched while
/// a form needs them: a Rent payment in its rent's other currency is saved
/// converted at its date's rate. Not kept: invalidating it after a failure
/// fetches again ("Try again"), and it isn't retried by itself.
final ecbRatesOnProvider = FutureProvider.autoDispose
    .family<FxRates, LocalDate>(
      (ref, date) => ref.watch(frankfurterProvider).onDate(date),
      retry: (_, _) => null,
    );
