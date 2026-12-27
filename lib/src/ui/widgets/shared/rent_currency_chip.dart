import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../providers/rent/rent_actions.dart';
import '../../../providers/rent/rent_providers.dart';
import 'currency_chip.dart';

/// The [CurrencyChip] in the app bar of Rent's overview and of a rent's
/// page: the currency they show every amount in. Picking one changes it on
/// all of them.
class RentCurrencyChip extends ConsumerWidget {
  const RentCurrencyChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => CurrencyChip(
    current: ref.watch(rentCurrencyProvider),
    onSelected: ref.read(rentActionsProvider).setCurrency,
    shows: 'amounts',
  );
}
