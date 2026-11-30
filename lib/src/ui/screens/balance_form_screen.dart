import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/finances/balance.dart';
import '../../models/finances/finances_math.dart';
import '../../models/shared/finance_currency.dart';
import '../../models/shared/year_month.dart';
import '../../providers/finances/finance_actions.dart';
import '../../providers/finances/finances_providers.dart';
import '../../providers/shared/exchange_rates_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../theme/app_theme.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/currency_switch.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/month_field.dart';

/// Adds a month-end balance, or edits one ([balanceId]).
class BalanceFormScreen extends ConsumerWidget {
  const BalanceFormScreen({this.balanceId, super.key});

  final int? balanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(balancesProvider).value;
    if (balances == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final balance = balanceId == null
        ? null
        : balances.where((balance) => balance.id == balanceId).firstOrNull;
    if (balanceId != null && balance == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Finances')),
        body: EmptyState(
          icon: Icons.search_off,
          title: "This balance isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/finances'),
            child: const Text('Go back'),
          ),
        ),
      );
    }
    return _BalanceForm(key: ValueKey(balanceId), balance: balance);
  }
}

class _BalanceForm extends ConsumerStatefulWidget {
  const _BalanceForm({this.balance, super.key});

  final Balance? balance;

  @override
  ConsumerState<_BalanceForm> createState() => _BalanceFormState();
}

class _BalanceFormState extends ConsumerState<_BalanceForm> {
  final _formKey = GlobalKey<FormState>();

  /// The balance's uuid; an edited balance keeps its own.
  late final _uuid = widget.balance?.uuid ?? newUuid();
  late final YearMonth _initialMonth;
  late final FinanceCurrency _initialCurrency;
  late final String _initialAmount;
  late final String _initialOtherSavings;
  late final bool _initialOneOff;
  late final String _initialNote;
  late YearMonth _month;
  late FinanceCurrency _currency;
  late bool _oneOff;
  late final TextEditingController _amount;
  late final TextEditingController _otherSavings;
  late final TextEditingController _note;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final balance = widget.balance;
    final thisMonth = YearMonth.of(ref.read(todayProvider));
    final latest = ref.read(balancesProvider).value?.lastOrNull;
    // A new balance is for the month after the latest one (this month at
    // most), in the currency that one is in.
    _initialMonth =
        balance?.month ??
        switch (latest?.month.addMonths(1)) {
          final next? when next.isBefore(thisMonth) => next,
          _ => thisMonth,
        };
    _initialCurrency =
        balance?.currency ??
        latest?.currency ??
        ref.read(financesCurrencyProvider);
    final formats = ref.read(formatsProvider);
    _initialAmount = balance == null ? '' : formats.input(balance.amount);
    // No other savings is an empty field: it's optional.
    _initialOtherSavings = balance == null || balance.otherSavings == 0
        ? ''
        : formats.input(balance.otherSavings);
    _initialOneOff = balance?.oneOff ?? false;
    _initialNote = balance?.note ?? '';
    _month = _initialMonth;
    _currency = _initialCurrency;
    _oneOff = _initialOneOff;
    _amount = TextEditingController(text: _initialAmount)
      ..addListener(_changed);
    _otherSavings = TextEditingController(text: _initialOtherSavings)
      ..addListener(_changed);
    _note = TextEditingController(text: _initialNote)..addListener(_changed);
  }

  @override
  void dispose() {
    _amount.dispose();
    _otherSavings.dispose();
    _note.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  bool get _dirty =>
      _month != _initialMonth ||
      _currency != _initialCurrency ||
      _amount.text != _initialAmount ||
      _otherSavings.text != _initialOtherSavings ||
      _oneOff != _initialOneOff ||
      _note.text != _initialNote;

  /// The other savings typed: 0 when the field is empty; null when it isn't
  /// a number.
  double? get _otherSavingsValue =>
      _otherSavings.text.trim().isEmpty ? 0 : parseDecimal(_otherSavings.text);

  /// The other balances (an edited one leaves itself out).
  List<Balance> _others() => [
    for (final balance in ref.read(balancesProvider).value ?? const <Balance>[])
      if (balance.uuid != _uuid) balance,
  ];

  /// Why [_month] can't be saved: another balance has it.
  String? _monthTaken(List<Balance> others) =>
      others.any((balance) => balance.month == _month)
      ? '${ref.read(formatsProvider).longMonth(_month)} has a balance '
            'already; edit that one instead.'
      : null;

  Future<void> _save() async {
    final valid = _formKey.currentState!.validate();
    if (_saving || !valid || _monthTaken(_others()) != null) return;
    setState(() => _saving = true);
    await ref
        .read(financeActionsProvider)
        .saveBalance(
          Balance(
            id: widget.balance?.id,
            uuid: _uuid,
            month: _month,
            amount: parseDecimal(_amount.text)!,
            currency: _currency,
            otherSavings: _otherSavingsValue!,
            oneOff: _oneOff,
            note: _oneOff ? _note.text.trim() : '',
          ),
        );
    if (mounted) context.pop();
  }

  Future<void> _confirmLeave() async {
    if (await confirmDiscard(context) && mounted) context.pop();
  }

  /// "+5 500 kr since Oct 2026": [value] in [code], green or red, then
  /// [text] in grey.
  Widget _figureLine(double value, String code, String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: ref.watch(formatsProvider).signedWholeMoney(value, code),
              style: TextStyle(
                color: FinanceColors.of(context).forValue(value),
              ),
            ),
            TextSpan(text: text),
          ],
        ),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final formats = ref.watch(formatsProvider);
    ref.watch(balancesProvider);
    final others = _others();
    final amount = parseDecimal(_amount.text);
    final code = _currency.code;

    // What the balance changed since the balance before its month, in its
    // currency, and what the month saved: that plus the other savings.
    final previous = others.where((b) => b.month.isBefore(_month)).lastOrNull;
    final converted = previous == null
        ? null
        : FinanceConverter(_currency, ref.watch(fxRatesProvider).value)(
            previous.amount,
            previous.currency,
          );
    final change = amount == null || converted == null
        ? null
        : amount - converted;
    final otherSavings = _otherSavingsValue;
    final saved = change == null || otherSavings == null || otherSavings == 0
        ? null
        : change + otherSavings;
    final since = previous == null
        ? ''
        : ' since ${formats.month(previous.month)}';
    const leftOut = ', left out of savings';

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(widget.balance == null ? 'New balance' : 'Edit balance'),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                MonthField(
                  month: _month,
                  last: YearMonth.of(ref.watch(todayProvider)),
                  errorText: _monthTaken(others),
                  onChanged: (month) => setState(() => _month = month),
                ),
                const SizedBox(height: 16),
                CurrencySwitch(
                  currency: _currency,
                  onChanged: (currency) => setState(() => _currency = currency),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r"[0-9.,\s']")),
                  ],
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText:
                        'Balance at the end of the month '
                        '(${formats.currencySymbol(code)})',
                  ),
                  validator: (text) {
                    if (text == null || text.trim().isEmpty) {
                      return 'Enter the balance';
                    }
                    return parseDecimal(text) == null
                        ? 'Enter a number, like 454000'
                        : null;
                  },
                ),
                // With other savings typed, the line under them says
                // whether the month is left out.
                if (change != null)
                  _figureLine(
                    change,
                    code,
                    '$since${_oneOff && saved == null ? leftOut : ''}',
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _otherSavings,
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
                        'Other savings (${formats.currencySymbol(code)})',
                    helperText:
                        'Optional: saved elsewhere, like a fund; not in the '
                        'balance',
                    helperMaxLines: 2,
                  ),
                  validator: (text) =>
                      text == null ||
                          text.trim().isEmpty ||
                          parseDecimal(text) != null
                      ? null
                      : 'Enter a number, like 3000',
                ),
                if (saved != null)
                  _figureLine(
                    saved,
                    code,
                    ' saved$since${_oneOff ? leftOut : ''}',
                  ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('One-off month'),
                  subtitle: const Text(
                    'Left out of savings and averages, like buying a flat',
                  ),
                  value: _oneOff,
                  onChanged: (value) => setState(() => _oneOff = value),
                ),
                if (_oneOff)
                  TextFormField(
                    controller: _note,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      hintText: 'e.g. Bought the flat',
                    ),
                  ),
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
