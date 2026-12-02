import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/rent/rent_math.dart';
import '../../models/rent/rent_payment.dart';
import '../../models/shared/ecb_conversion.dart';
import '../../models/shared/finance_currency.dart';
import '../../models/shared/local_date.dart';
import '../../providers/rent/rent_actions.dart';
import '../../providers/rent/rent_providers.dart';
import '../../providers/shared/exchange_rates_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../theme/app_theme.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/currency_switch.dart';
import '../widgets/shared/date_field.dart';
import '../widgets/shared/empty_state.dart';

/// Adds a payment ([paymentId] null) or edits one: its rent, date, currency
/// and amount, and, as you type, what it comes to in the rent's currency
/// (at the ECB rate of its date, when it's in the other one) and what it
/// pays, oldest month first. A new payment is for [rentId], else for the
/// rent of the latest payment.
class RentPaymentFormScreen extends ConsumerWidget {
  const RentPaymentFormScreen({this.rentId, this.paymentId, super.key});

  final int? rentId;
  final int? paymentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figures = ref.watch(rentFiguresProvider);
    if (figures == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final rentId = this.rentId;
    final work = rentId == null ? null : figures.workOf(rentId);
    if (rentId != null && work == null) {
      return _message(
        context,
        "This rent isn't here",
        'It may have been '
            'deleted.',
      );
    }
    final payment = work?.payments
        .where((payment) => payment.id == paymentId)
        .firstOrNull;
    if (paymentId != null && payment == null) {
      return _message(
        context,
        "This payment isn't here",
        'It may have been deleted.',
      );
    }
    final initial = rentId ?? figures.lastPaid?.id;
    if (initial == null) {
      return _message(context, 'Add a rent first', 'Payments are for a rent.');
    }
    return _PaymentForm(
      statuses: figures.statuses,
      payment: payment,
      rentId: initial,
    );
  }

  Widget _message(BuildContext context, String title, String message) =>
      Scaffold(
        appBar: AppBar(title: const Text('Rent')),
        body: EmptyState(
          icon: Icons.search_off,
          title: title,
          message: message,
          action: FilledButton(
            onPressed: () => context.go('/rent'),
            child: const Text('Back to Rent'),
          ),
        ),
      );
}

class _PaymentForm extends ConsumerStatefulWidget {
  const _PaymentForm({
    required this.statuses,
    required this.payment,
    required this.rentId,
  });

  /// Every rent's status now (with [payment] when editing).
  final List<RentStatus> statuses;

  /// Null for a new payment.
  final RentPayment? payment;

  /// The rent it starts on.
  final int rentId;

  @override
  ConsumerState<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends ConsumerState<_PaymentForm> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: switch (widget.payment?.amount) {
      final amount? => ref.read(formatsProvider).input(amount),
      null => '',
    },
  );
  late final String _uuid = widget.payment?.uuid ?? newUuid();
  late final LocalDate _initialDate =
      widget.payment?.date ?? ref.read(todayProvider);
  late LocalDate _date = _initialDate;
  late int _rentId = widget.rentId;
  late final FinanceCurrency _initialCurrency =
      widget.payment?.currency ?? _status.work.lastCurrency;
  late FinanceCurrency _currency = _initialCurrency;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  RentStatus get _status => widget.statuses.firstWhere(
    (status) => status.rent.id == _rentId,
    orElse: () => widget.statuses.first,
  );

  /// The edited payment's saved conversion, while its rate still applies:
  /// the same date, the same currency, and a rent in the same currency.
  EcbConversion? get _savedConversion {
    final payment = widget.payment;
    final conversion = payment?.conversion;
    if (payment == null || conversion == null) return null;
    final was = widget.statuses
        .where((status) => status.rent.id == payment.rentId)
        .firstOrNull
        ?.rent
        .currency;
    return payment.date == _date &&
            payment.currency == _currency &&
            was == _status.rent.currency
        ? conversion
        : null;
  }

  bool get _dirty {
    final payment = widget.payment;
    if (payment == null) {
      return _amount.text.trim().isNotEmpty ||
          _date != _initialDate ||
          _rentId != widget.rentId ||
          _currency != _initialCurrency;
    }
    return parseDecimal(_amount.text) != payment.amount ||
        _date != payment.date ||
        _rentId != payment.rentId ||
        _currency != payment.currency;
  }

  String? _validate(String? text) {
    if (text == null || text.trim().isEmpty) return 'Enter the amount';
    final amount = parseDecimal(text);
    if (amount == null) return 'Enter a number, like 9800';
    return amount > 0 ? null : 'Enter more than 0';
  }

  /// Saves it; one in the rent's other currency waits for its date's ECB
  /// rate, and isn't saved when the rate can't be fetched (the form says
  /// why, with "Try again").
  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final rent = _status.rent;
    final amount = parseDecimal(_amount.text)!;
    final actions = ref.read(rentActionsProvider);
    setState(() => _saving = true);
    EcbConversion? conversion;
    if (_currency != rent.currency) {
      conversion = _savedConversion?.withAmount(amount);
      if (conversion == null) {
        try {
          final rates = await ref.read(ecbRatesOnProvider(_date).future);
          conversion = EcbConversion.of(
            amount,
            _currency,
            rent.currency,
            rates,
          );
        } on Object {
          conversion = null;
        }
      }
      if (conversion == null) {
        if (mounted) setState(() => _saving = false);
        return;
      }
    }
    await actions.savePayment(
      RentPayment(
        id: widget.payment?.id,
        uuid: _uuid,
        rentId: rent.id!,
        date: _date,
        amount: amount,
        currency: _currency,
        conversion: conversion,
      ),
    );
    if (mounted) context.pop();
  }

  Future<void> _confirmLeave() async {
    if (await confirmDiscard(context) && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final finance = FinanceColors.of(context);
    final status = _status;
    final rent = status.rent;
    final code = rent.currency.code;
    final amount = parseDecimal(_amount.text);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    // In the rent's other currency, it comes to its date's ECB rate (the
    // saved one while it still applies).
    final needsRate = _currency != rent.currency;
    final saved = needsRate ? _savedConversion : null;
    final rates = needsRate && saved == null
        ? ref.watch(ecbRatesOnProvider(_date))
        : null;
    EcbConversion? conversion;
    if (saved != null) {
      conversion = saved.withAmount(amount ?? 0);
    } else if (rates?.value case final rates?) {
      conversion = EcbConversion.of(
        amount ?? 0,
        _currency,
        rent.currency,
        rates,
      );
    }
    final inRent = needsRate ? conversion?.amount : amount;
    final effect = amount == null || amount <= 0 || inRent == null
        ? null
        : status.effectOf(
            inRent,
            replacing: widget.payment?.rentId == _rentId
                ? widget.payment!.inRent
                : 0,
          );

    Widget? rateLine;
    if (needsRate) {
      if (conversion != null) {
        final rate =
            'the ECB rate of ${formats.date(conversion.date)}: 1 € = '
            '${formats.input(conversion.perEuro(_currency))} kr';
        rateLine = Text(
          amount != null && amount > 0
              ? '= ${formats.amount(conversion.amount, code)} at $rate'
              : 'Converted into $code at $rate',
          style: secondary,
        );
      } else if (rates != null && rates.hasError && !rates.isLoading) {
        rateLine = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Couldn't fetch the ECB rate of ${formats.date(_date)}: "
              '${rates.error}. A payment in ${_currency.code} is saved '
              'converted into $code, so it waits for the rate.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(ecbRatesOnProvider(_date)),
              child: const Text('Try again'),
            ),
          ],
        );
      } else if (rates != null && rates.hasValue) {
        rateLine = Text(
          'The ECB has no ${_currency.code} rate for ${formats.date(_date)}.',
          style: secondary,
        );
      } else {
        rateLine = Text(
          'Fetching the ECB rate of ${formats.date(_date)}…',
          style: secondary,
        );
      }
    }

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(widget.payment == null ? 'Add payment' : 'Edit payment'),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: rent.id,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Rent',
                    helperText:
                        '${formats.amount(status.monthRent, code)} a month',
                  ),
                  items: [
                    for (final status in widget.statuses)
                      DropdownMenuItem(
                        value: status.rent.id,
                        child: Text(
                          status.rent.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) setState(() => _rentId = id);
                  },
                ),
                const SizedBox(height: 16),
                DateField(
                  label: 'Date',
                  date: _date,
                  last: ref.watch(todayProvider),
                  onChanged: (date) => setState(() => _date = date),
                ),
                const SizedBox(height: 16),
                CurrencySwitch(
                  currency: _currency,
                  onChanged: (currency) => setState(() => _currency = currency),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _amount,
                  autofocus: widget.payment == null,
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
                        'Amount (${formats.currencySymbol(_currency.code)})',
                  ),
                  validator: _validate,
                ),
                if (rateLine != null) ...[const SizedBox(height: 8), rateLine],
                if (effect != null &&
                    (effect.parts.isNotEmpty || effect.ahead > 0)) ...[
                  const SizedBox(height: 12),
                  Text('It pays, oldest month first:', style: secondary),
                  const SizedBox(height: 4),
                  for (final part in effect.parts)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text:
                                  '${formats.longMonth(part.month)}: '
                                  '${formats.amount(part.amount, code)}',
                            ),
                            if (part.left > 0)
                              TextSpan(
                                text:
                                    ' · ${formats.amount(part.left, code)} '
                                    'left',
                                style: TextStyle(
                                  color: theme.colorScheme.tertiary,
                                ),
                              )
                            else
                              TextSpan(
                                text: ' · now paid in full',
                                style: TextStyle(color: finance.gain),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (effect.ahead > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        status.ended
                            ? '${formats.amount(effect.ahead, code)} more '
                                  'than its rent'
                            : '${formats.amount(effect.ahead, code)} paid '
                                  'ahead, for the next months',
                        style: secondary,
                      ),
                    ),
                ],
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
