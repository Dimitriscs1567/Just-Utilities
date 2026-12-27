import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shared/finance_currency.dart';
import '../../models/shared/fx_rates.dart';
import '../../models/shared/shown_money.dart';
import 'exchange_rates_providers.dart';
import 'formats_providers.dart';

/// How a page shows the money of something in `own` while `picked` is on
/// its utility's chip.
final shownMoneyProvider =
    Provider.family<
      ShownMoney,
      ({FinanceCurrency own, FinanceCurrency picked})
    >(
      (ref, currencies) => ShownMoney(
        ref.watch(formatsProvider),
        own: currencies.own,
        picked: currencies.picked,
        factor: convertMoney(
          1,
          currencies.own.code,
          currencies.picked.code,
          ref.watch(fxRatesProvider).value,
        ),
      ),
    );
