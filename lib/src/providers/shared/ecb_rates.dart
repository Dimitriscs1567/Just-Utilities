import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/prices/frankfurter.dart';
import '../finances/finances_providers.dart';
import '../projects/projects_providers.dart';
import '../rent/rent_providers.dart';
import 'exchange_rates_providers.dart';

/// Whether a utility shows something in a currency it isn't in, so it
/// needs today's ECB rates: Finances (an amount not in the currency on its
/// chip), Projects (a company not in the one on its chip) or Rent (a rent
/// not in the one on its chip).
final ratesNeededProvider = Provider<bool>(
  (ref) =>
      ref.watch(financesNeedRatesProvider) ||
      ref.watch(projectsNeedRatesProvider) ||
      ref.watch(rentNeedRatesProvider),
);

/// How fetching today's ECB rates went.
class EcbRatesState {
  const EcbRatesState({this.fetching = false, this.failure});

  final bool fetching;

  /// Why the last fetch failed; null when it didn't.
  final String? failure;
}

/// Fetches today's ECB rates when a utility needs them
/// ([ratesNeededProvider]): once a run, as soon as the need comes up (at
/// the start, or after a chip or an amount changes), and again on [retry].
/// It's started with the app and kept for its lifetime. (Stocks' refresh
/// saves the rates too, when a stock isn't in €.)
final ecbRatesProvider = NotifierProvider<EcbRates, EcbRatesState>(
  EcbRates.new,
);

class EcbRates extends Notifier<EcbRatesState> {
  bool _tried = false;

  @override
  EcbRatesState build() {
    ref.listen(ratesNeededProvider, (_, need) {
      if (need && !_tried) Future.microtask(_fetch);
    }, fireImmediately: true);
    return const EcbRatesState();
  }

  /// Fetches the rates again (after a failure).
  Future<void> retry() => _fetch();

  Future<void> _fetch() async {
    if (state.fetching) return;
    _tried = true;
    state = const EcbRatesState(fetching: true);
    String? failure;
    try {
      final rates = await ref.read(frankfurterProvider).latest();
      await ref.read(exchangeRatesProvider).save(rates);
    } on FxException catch (e) {
      failure = e.message;
    } on Object catch (error) {
      debugPrint('Fetching the ECB rates failed: $error');
      failure = "Couldn't fetch the ECB rates";
    }
    if (ref.mounted) state = EcbRatesState(failure: failure);
  }
}
