import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/balance.dart';
import '../../models/finance_currency.dart';
import '../../models/finances_math.dart';
import '../../models/year_month.dart';
import '../../providers/exchange_rates_providers.dart';
import '../../providers/finance_actions.dart';
import '../../providers/finances_providers.dart';
import '../../providers/formats_providers.dart';
import '../../providers/today_providers.dart';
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
  late final bool _initialOneOff;
  late final String _initialNote;
  late YearMonth _month;
  late FinanceCurrency _currency;
  late bool _oneOff;
  late final TextEditingController _amount;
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
    _initialAmount = balance == null
        ? ''
        : ref.read(formatsProvider).input(balance.amount);
    _initialOneOff = balance?.oneOff ?? false;
    _initialNote = balance?.note ?? '';
    _month = _initialMonth;
    _currency = _initialCurrency;
    _oneOff = _initialOneOff;
    _amount = TextEditingController(text: _initialAmount)
      ..addListener(_changed);
    _note = TextEditingController(text: _initialNote)..addListener(_changed);
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  bool get _dirty =>
      _month != _initialMonth ||
      _currency != _initialCurrency ||
      _amount.text != _initialAmount ||
      _oneOff != _initialOneOff ||
      _note.text != _initialNote;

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
            oneOff: _oneOff,
            note: _oneOff ? _note.text.trim() : '',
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
    ref.watch(balancesProvider);
    final others = _others();
    final amount = parseDecimal(_amount.text);
    final code = _currency.code;

    // What it adds since the balance before its month, in its currency.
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
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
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
                if (change != null && previous != null) ...[
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formats.signedWholeMoney(change, code),
                          style: TextStyle(
                            color: FinanceColors.of(context).forValue(change),
                          ),
                        ),
                        TextSpan(
                          text:
                              ' since ${formats.month(previous.month)}'
                              '${_oneOff ? ', left out of savings' : ''}',
                        ),
                      ],
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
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
