import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/prices/frankfurter.dart';
import 'exchange_rates_providers.dart';
import 'finances_providers.dart';

/// How fetching Finances' exchange rate went.
class FinancesRatesState {
  const FinancesRatesState({this.fetching = false, this.failure});

  final bool fetching;

  /// Why the last fetch failed; null when it didn't.
  final String? failure;
}

/// Fetches today's ECB rates when Finances needs them (some amount isn't in
/// the totals' currency): once a run, as soon as the need comes up (at the
/// start, or after the chip or an amount changes), and again on [retry].
/// It's started with the app and kept for its lifetime.
final financesRatesProvider =
    NotifierProvider<FinancesRates, FinancesRatesState>(FinancesRates.new);

class FinancesRates extends Notifier<FinancesRatesState> {
  bool _tried = false;

  @override
  FinancesRatesState build() {
    ref.listen(financesNeedRatesProvider, (_, need) {
      if (need && !_tried) Future.microtask(_fetch);
    }, fireImmediately: true);
    return const FinancesRatesState();
  }

  /// Fetches the rates again (after a failure).
  Future<void> retry() => _fetch();

  Future<void> _fetch() async {
    if (state.fetching) return;
    _tried = true;
    state = const FinancesRatesState(fetching: true);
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
    if (ref.mounted) state = FinancesRatesState(failure: failure);
  }
}
