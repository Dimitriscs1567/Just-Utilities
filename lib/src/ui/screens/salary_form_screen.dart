import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/finances/salary.dart';
import '../../models/shared/finance_currency.dart';
import '../../models/shared/year_month.dart';
import '../../providers/finances/finance_actions.dart';
import '../../providers/finances/finances_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/currency_switch.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/month_field.dart';

/// Adds a month's salary, or edits one ([salaryId]).
class SalaryFormScreen extends ConsumerWidget {
  const SalaryFormScreen({this.salaryId, super.key});

  final int? salaryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salaries = ref.watch(salariesProvider).value;
    if (salaries == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final salary = salaryId == null
        ? null
        : salaries.where((salary) => salary.id == salaryId).firstOrNull;
    if (salaryId != null && salary == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Finances')),
        body: EmptyState(
          icon: Icons.search_off,
          title: "This salary isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/finances'),
            child: const Text('Go back'),
          ),
        ),
      );
    }
    return _SalaryForm(key: ValueKey(salaryId), salary: salary);
  }
}

class _SalaryForm extends ConsumerStatefulWidget {
  const _SalaryForm({this.salary, super.key});

  final Salary? salary;

  @override
  ConsumerState<_SalaryForm> createState() => _SalaryFormState();
}

class _SalaryFormState extends ConsumerState<_SalaryForm> {
  final _formKey = GlobalKey<FormState>();

  /// The salary's uuid; an edited salary keeps its own.
  late final _uuid = widget.salary?.uuid ?? newUuid();
  late final YearMonth _initialMonth;
  late final FinanceCurrency _initialCurrency;
  late final String _initialNet;
  late final String _initialGross;
  late YearMonth _month;
  late FinanceCurrency _currency;
  late final TextEditingController _net;
  late final TextEditingController _gross;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final salary = widget.salary;
    final formats = ref.read(formatsProvider);
    final thisMonth = YearMonth.of(ref.read(todayProvider));
    final latest = ref.read(salariesProvider).value?.lastOrNull;
    // A new salary is for the month after the latest one (this month at
    // most), in the currency that one is in.
    _initialMonth =
        salary?.month ??
        switch (latest?.month.addMonths(1)) {
          final next? when next.isBefore(thisMonth) => next,
          _ => thisMonth,
        };
    _initialCurrency =
        salary?.currency ??
        latest?.currency ??
        ref.read(financesCurrencyProvider);
    _initialNet = salary == null ? '' : formats.input(salary.net);
    _initialGross = salary == null ? '' : formats.input(salary.gross);
    _month = _initialMonth;
    _currency = _initialCurrency;
    _net = TextEditingController(text: _initialNet)..addListener(_changed);
    _gross = TextEditingController(text: _initialGross)..addListener(_changed);
  }

  @override
  void dispose() {
    _net.dispose();
    _gross.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  bool get _dirty =>
      _month != _initialMonth ||
      _currency != _initialCurrency ||
      _net.text != _initialNet ||
      _gross.text != _initialGross;

  /// Why [_month] can't be saved: another salary has it.
  String? _monthTaken() {
    final salaries = ref.read(salariesProvider).value ?? const <Salary>[];
    return salaries.any((s) => s.uuid != _uuid && s.month == _month)
        ? '${ref.read(formatsProvider).longMonth(_month)} has a salary '
              'already; edit that one instead.'
        : null;
  }

  Future<void> _save() async {
    final valid = _formKey.currentState!.validate();
    if (_saving || !valid || _monthTaken() != null) return;
    setState(() => _saving = true);
    await ref
        .read(financeActionsProvider)
        .saveSalary(
          Salary(
            id: widget.salary?.id,
            uuid: _uuid,
            month: _month,
            net: parseDecimal(_net.text)!,
            gross: parseDecimal(_gross.text)!,
            currency: _currency,
          ),
        );
    if (mounted) context.pop();
  }

  Future<void> _confirmLeave() async {
    if (await confirmDiscard(context) && mounted) context.pop();
  }

  String? _positive(String? text, String missing) {
    if (text == null || text.trim().isEmpty) return missing;
    final value = parseDecimal(text);
    if (value == null) return 'Enter a number, like 45603';
    if (value <= 0) return 'Enter a number above zero';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    ref.watch(salariesProvider);
    final code = _currency.code;
    final symbol = formats.currencySymbol(code);
    final net = parseDecimal(_net.text);
    final gross = parseDecimal(_gross.text);
    final valid = net != null && gross != null && net > 0 && net <= gross;
    final numbers = [FilteringTextInputFormatter.allow(RegExp(r"[0-9.,\s']"))];
    const keyboard = TextInputType.numberWithOptions(decimal: true);

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(widget.salary == null ? 'New salary' : 'Edit salary'),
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
                  errorText: _monthTaken(),
                  onChanged: (month) => setState(() => _month = month),
                ),
                const SizedBox(height: 16),
                CurrencySwitch(
                  currency: _currency,
                  onChanged: (currency) => setState(() => _currency = currency),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _net,
                  keyboardType: keyboard,
                  inputFormatters: numbers,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Net, paid out ($symbol)',
                  ),
                  validator: (text) => _positive(text, 'Enter the net salary'),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _gross,
                  keyboardType: keyboard,
                  inputFormatters: numbers,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  decoration: InputDecoration(
                    labelText: 'Gross, before tax ($symbol)',
                  ),
                  validator: (text) {
                    final problem = _positive(text, 'Enter the gross salary');
                    if (problem != null) return problem;
                    final net = parseDecimal(_net.text);
                    return net != null && net > parseDecimal(text!)!
                        ? "Gross can't be less than net"
                        : null;
                  },
                ),
                const SizedBox(height: 16),
                if (valid)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Text(
                        'Tax ${formats.wholeMoney(gross - net, code)} · '
                        '${formats.shortPercent((gross - net) / gross)} of '
                        'gross',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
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
