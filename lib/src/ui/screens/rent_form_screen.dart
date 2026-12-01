import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/rent/rent.dart';
import '../../models/rent/rent_math.dart';
import '../../models/shared/finance_currency.dart';
import '../../models/shared/year_month.dart';
import '../../providers/rent/rent_actions.dart';
import '../../providers/rent/rent_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/currency_switch.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/month_field.dart';

/// Adds a rent ([rentId] null) or edits one: its name, currency, rent a
/// month, first month and optional last month.
class RentFormScreen extends ConsumerWidget {
  const RentFormScreen({this.rentId, super.key});

  final int? rentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = rentId;
    if (id == null) return const _RentForm(work: null);
    final figures = ref.watch(rentFiguresProvider);
    if (figures == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final work = figures.workOf(id);
    if (work == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Rent')),
        body: EmptyState(
          icon: Icons.search_off,
          title: "This rent isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/rent'),
            child: const Text('Back to Rent'),
          ),
        ),
      );
    }
    return _RentForm(work: work);
  }
}

class _RentForm extends ConsumerStatefulWidget {
  const _RentForm({required this.work});

  /// The rent being edited, with its changes and payments; null for a new
  /// one.
  final RentWork? work;

  @override
  ConsumerState<_RentForm> createState() => _RentFormState();
}

class _RentFormState extends ConsumerState<_RentForm> {
  final _formKey = GlobalKey<FormState>();
  late final Rent? _rent = widget.work?.rent;
  late final _name = TextEditingController(text: _rent?.name ?? '');
  late final _amount = TextEditingController(
    text: switch (_rent?.amount) {
      final amount? => ref.read(formatsProvider).input(amount),
      null => '',
    },
  );
  late final String _uuid = _rent?.uuid ?? newUuid();
  late final FinanceCurrency _initialCurrency =
      _rent?.currency ?? ref.read(rentCurrencyProvider);
  late FinanceCurrency _currency = _initialCurrency;
  late final YearMonth _initialFirst =
      _rent?.firstMonth ?? YearMonth.of(ref.read(todayProvider));
  late YearMonth _first = _initialFirst;
  late YearMonth? _last = _rent?.lastMonth;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _name.text.trim() != (_rent?.name ?? '') ||
      (_rent == null
          ? _amount.text.trim().isNotEmpty
          : parseDecimal(_amount.text) != _rent.amount) ||
      _currency != _initialCurrency ||
      _first != _initialFirst ||
      _last != _rent?.lastMonth;

  String? _validateAmount(String? text) {
    if (text == null || text.trim().isEmpty) return 'Enter the rent';
    final amount = parseDecimal(text);
    if (amount == null) return 'Enter a number, like 9500';
    return amount > 0 ? null : 'Enter more than 0';
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final router = GoRouter.of(context);
    final saved = await ref
        .read(rentActionsProvider)
        .saveRent(
          Rent(
            id: _rent?.id,
            uuid: _uuid,
            name: _name.text.trim(),
            currency: _currency,
            firstMonth: _first,
            lastMonth: _last,
            amount: parseDecimal(_amount.text)!,
          ),
        );
    if (!mounted) return;
    // A new rent opens, as its payments come next.
    if (_rent == null) {
      router.go('/rent/${saved.id}');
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
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final hasPayments = work?.payments.isNotEmpty ?? false;
    final name = _name.text.trim().isEmpty ? 'It' : _name.text.trim();
    // The first month's rent is the rent's own: it stays before the first
    // change, and not after the last month.
    final firstChange = work?.changes
        .where((change) => change.month.isAfter(_initialFirst))
        .firstOrNull
        ?.month;
    final far = YearMonth(today.year + 50, 12);
    var firstLimit = far;
    if (firstChange != null) firstLimit = firstChange.addMonths(-1);
    if (_last case final last? when last.isBefore(firstLimit)) {
      firstLimit = last;
    }

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(_rent == null ? 'Add rent' : 'Edit rent'),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                TextFormField(
                  controller: _name,
                  autofocus: _rent == null,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    hintText: 'Apartment',
                  ),
                  validator: (text) => text == null || text.trim().isEmpty
                      ? 'Enter a name'
                      : null,
                ),
                const SizedBox(height: 16),
                CurrencySwitch(
                  currency: _currency,
                  enabled: !hasPayments,
                  onChanged: (currency) => setState(() => _currency = currency),
                ),
                const SizedBox(height: 8),
                Text(
                  hasPayments
                      ? "$name has payments, so its currency can't change."
                      : 'Its rent is in this currency; a payment in the '
                            "other one is saved converted at its date's ECB "
                            "rate. It can't change once it has payments.",
                  style: secondary,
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
                  decoration: InputDecoration(
                    labelText:
                        'Rent per month '
                        '(${formats.currencySymbol(_currency.code)})',
                    helperText: firstChange == null
                        ? null
                        : 'From the first month until '
                              '${formats.longMonth(firstChange)}, when it '
                              'changes',
                  ),
                  validator: _validateAmount,
                ),
                const SizedBox(height: 16),
                MonthField(
                  label: 'First month',
                  month: _first,
                  last: firstLimit,
                  onChanged: (month) => setState(() => _first = month),
                ),
                const SizedBox(height: 16),
                MonthField(
                  label: 'Last month (optional)',
                  month: _last,
                  first: _first,
                  last: far,
                  emptyText: 'None',
                  helperText:
                      'Leave it empty while the rent goes on: a new month '
                      'comes on each 1st.',
                  onChanged: (month) => setState(() => _last = month),
                  onCleared: () => setState(() => _last = null),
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
