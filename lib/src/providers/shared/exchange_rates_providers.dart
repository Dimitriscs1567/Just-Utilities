import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shared/fx_rates.dart';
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
