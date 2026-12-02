import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/cars/car.dart';
import '../../models/cars/cars_math.dart';
import '../../models/shared/ecb_conversion.dart';
import '../../models/shared/finance_currency.dart';
import '../../models/shared/local_date.dart';
import '../../providers/cars/car_actions.dart';
import '../../providers/cars/cars_providers.dart';
import '../../providers/shared/exchange_rates_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/currency_switch.dart';
import '../widgets/shared/date_field.dart';
import '../widgets/shared/empty_state.dart';

/// Adds a car ([carId] null) or edits one: its name, licence plate,
/// purchase date and cost in EUR or SEK, and, as you type, the cost in the
/// other currency at the ECB rate of the purchase date, which is saved
/// with it.
class CarFormScreen extends ConsumerWidget {
  const CarFormScreen({this.carId, super.key});

  final int? carId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = carId;
    if (id == null) return const _CarForm(work: null);
    final figures = ref.watch(carsFiguresProvider);
    if (figures == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final work = figures.workOf(id);
    if (work == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cars')),
        body: EmptyState(
          icon: Icons.search_off,
          title: "This car isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/cars'),
            child: const Text('Back to Cars'),
          ),
        ),
      );
    }
    return _CarForm(work: work);
  }
}

class _CarForm extends ConsumerStatefulWidget {
  const _CarForm({required this.work});

  /// The car being edited, with its kilometers and tyres; null for a new
  /// one.
  final CarWork? work;

  @override
  ConsumerState<_CarForm> createState() => _CarFormState();
}

class _CarFormState extends ConsumerState<_CarForm> {
  final _formKey = GlobalKey<FormState>();
  late final Car? _car = widget.work?.car;
  late final _name = TextEditingController(text: _car?.name ?? '');
  late final _plate = TextEditingController(text: _car?.plate ?? '');
  late final _cost = TextEditingController(
    text: switch (_car?.cost) {
      final cost? => ref.read(formatsProvider).input(cost),
      null => '',
    },
  );
  late final String _uuid = _car?.uuid ?? newUuid();
  late final LocalDate _initialBought = _car?.bought ?? ref.read(todayProvider);
  late LocalDate _bought = _initialBought;
  late final FinanceCurrency _initialCurrency =
      _car?.currency ?? ref.read(carsCurrencyProvider);
  late FinanceCurrency _currency = _initialCurrency;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _plate.addListener(() => setState(() {}));
    _cost.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _plate.dispose();
    _cost.dispose();
    super.dispose();
  }

  /// The edited car's saved conversion, while its rate still applies: the
  /// same purchase date and currency.
  EcbConversion? get _savedConversion {
    final car = _car;
    return car != null && car.bought == _bought && car.currency == _currency
        ? car.conversion
        : null;
  }

  bool get _dirty =>
      _name.text.trim() != (_car?.name ?? '') ||
      _plate.text.trim() != (_car?.plate ?? '') ||
      (_car == null
          ? _cost.text.trim().isNotEmpty
          : parseDecimal(_cost.text) != _car.cost) ||
      _currency != _initialCurrency ||
      _bought != _initialBought;

  String? _validateCost(String? text) {
    if (text == null || text.trim().isEmpty) return 'Enter what it cost';
    final cost = parseDecimal(text);
    if (cost == null) return 'Enter a number, like 289000';
    return cost > 0 ? null : 'Enter more than 0';
  }

  /// Saves it once its cost is converted at the purchase date's ECB rate;
  /// when the rate can't be fetched it isn't saved (the form says why,
  /// with "Try again").
  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final cost = parseDecimal(_cost.text)!;
    final actions = ref.read(carActionsProvider);
    final router = GoRouter.of(context);
    setState(() => _saving = true);
    var conversion = _savedConversion?.withAmount(cost);
    if (conversion == null) {
      try {
        final rates = await ref.read(ecbRatesOnProvider(_bought).future);
        conversion = EcbConversion.of(cost, _currency, _currency.other, rates);
      } on Object {
        conversion = null;
      }
    }
    if (conversion == null) {
      if (mounted) setState(() => _saving = false);
      return;
    }
    final saved = await actions.saveCar(
      Car(
        id: _car?.id,
        uuid: _uuid,
        name: _name.text.trim(),
        plate: _plate.text.trim(),
        bought: _bought,
        cost: cost,
        currency: _currency,
        conversion: conversion,
      ),
    );
    if (!mounted) return;
    // A new car opens, as its kilometers and tyres come next.
    if (_car == null) {
      router.go('/cars/${saved.id}');
    } else {
      router.pop();
    }
  }

  Future<void> _confirmLeave() async {
    if (await confirmDiscard(context) && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final today = ref.watch(todayProvider);
    final work = widget.work;
    final cost = parseDecimal(_cost.text);
    final other = _currency.other;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    // Its kilometers and fittings can't start before it was bought.
    var last = today;
    if (work?.summary.first?.lastDay case final day? when day.isBefore(last)) {
      last = day;
    }
    if (work?.fittings.firstOrNull?.date case final day?
        when day.isBefore(last)) {
      last = day;
    }

    // The cost in the other currency, at the purchase date's ECB rate (the
    // saved one while it still applies).
    final saved = _savedConversion;
    final rates = saved == null ? ref.watch(ecbRatesOnProvider(_bought)) : null;
    EcbConversion? conversion;
    if (saved != null) {
      conversion = saved.withAmount(cost ?? 0);
    } else if (rates?.value case final rates?) {
      conversion = EcbConversion.of(cost ?? 0, _currency, other, rates);
    }
    final Widget rateLine;
    if (conversion != null) {
      final rate =
          'the ECB rate of ${formats.date(conversion.date)}: 1 € = '
          '${formats.input(conversion.perEuro(_currency))} kr';
      rateLine = Text(
        cost != null && cost > 0
            ? '= ${formats.amount(conversion.amount, other.code)} at $rate'
            : 'Saved in ${other.code} too, at $rate',
        style: secondary,
      );
    } else if (rates != null && rates.hasError && !rates.isLoading) {
      rateLine = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Couldn't fetch the ECB rate of ${formats.date(_bought)}: "
            '${rates.error}. The cost is saved in ${other.code} too, at '
            'that rate, so it waits for it.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          TextButton(
            onPressed: () => ref.invalidate(ecbRatesOnProvider(_bought)),
            child: const Text('Try again'),
          ),
        ],
      );
    } else if (rates != null && rates.hasValue) {
      rateLine = Text(
        'The ECB has no ${other.code} rate for ${formats.date(_bought)}.',
        style: secondary,
      );
    } else {
      rateLine = Text(
        'Fetching the ECB rate of ${formats.date(_bought)}…',
        style: secondary,
      );
    }

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(_car == null ? 'Add car' : 'Edit car'),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                TextFormField(
                  controller: _name,
                  autofocus: _car == null,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    hintText: 'Volvo V60',
                  ),
                  validator: (text) => text == null || text.trim().isEmpty
                      ? 'Enter a name'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _plate,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Licence plate',
                    hintText: 'ABC 123',
                  ),
                  validator: (text) => text == null || text.trim().isEmpty
                      ? 'Enter the licence plate'
                      : null,
                ),
                const SizedBox(height: 16),
                DateField(
                  label: 'Bought on',
                  date: _bought,
                  last: last,
                  helperText: last.isBefore(today)
                      ? 'Not after ${formats.date(last)}, as its '
                            'kilometers or tyres start then.'
                      : null,
                  onChanged: (date) => setState(() => _bought = date),
                ),
                const SizedBox(height: 16),
                CurrencySwitch(
                  currency: _currency,
                  onChanged: (currency) => setState(() => _currency = currency),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _cost,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r"[0-9.,\s']")),
                  ],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  decoration: InputDecoration(
                    labelText:
                        'Cost (${formats.currencySymbol(_currency.code)})',
                  ),
                  validator: _validateCost,
                ),
                const SizedBox(height: 8),
                rateLine,
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
