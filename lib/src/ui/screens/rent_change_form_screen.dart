import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/rent/rent_change.dart';
import '../../models/rent/rent_math.dart';
import '../../models/shared/year_month.dart';
import '../../providers/rent/rent_actions.dart';
import '../../providers/rent/rent_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/month_field.dart';

/// Changes [rentId]'s rent from a month on ([changeId] null) or edits a
/// change: the month it starts and the new rent a month, with, as you
/// type, what it was before.
class RentChangeFormScreen extends ConsumerWidget {
  const RentChangeFormScreen({required this.rentId, this.changeId, super.key});

  final int rentId;
  final int? changeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figures = ref.watch(rentFiguresProvider);
    if (figures == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final work = figures.workOf(rentId);
    final change = work?.changes
        .where((change) => change.id == changeId)
        .firstOrNull;
    if (work == null || (changeId != null && change == null)) {
      return _message(
        context,
        work == null ? "This rent isn't here" : "This change isn't here",
        'It may have been deleted.',
      );
    }
    final rent = work.rent;
    final last = rent.lastMonth;
    if (change == null && last != null && !last.isAfter(rent.firstMonth)) {
      return _message(
        context,
        '${rent.name} has one month',
        'Its rent can change only after its first month; edit the rent '
            'instead.',
      );
    }
    return _ChangeForm(work: work, change: change);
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

class _ChangeForm extends ConsumerStatefulWidget {
  const _ChangeForm({required this.work, required this.change});

  /// The rent, with its changes ([change] among them when editing).
  final RentWork work;

  /// Null for a new change.
  final RentChange? change;

  @override
  ConsumerState<_ChangeForm> createState() => _ChangeFormState();
}

class _ChangeFormState extends ConsumerState<_ChangeForm> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: switch (widget.change?.amount) {
      final amount? => ref.read(formatsProvider).input(amount),
      null => '',
    },
  );
  late final String _uuid = widget.change?.uuid ?? newUuid();
  late final YearMonth _initialMonth = widget.change?.month ?? _firstPick();
  late YearMonth _month = _initialMonth;
  bool _saving = false;

  /// The month a new change starts on: next month, but after the first
  /// month and not after the last.
  YearMonth _firstPick() {
    final rent = widget.work.rent;
    var month = YearMonth.of(ref.read(todayProvider)).addMonths(1);
    final earliest = rent.firstMonth.addMonths(1);
    if (month.isBefore(earliest)) month = earliest;
    final last = rent.lastMonth;
    return last != null && month.isAfter(last) ? last : month;
  }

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

  /// The rent's other changes (all of them for a new one).
  List<RentChange> get _others => [
    for (final change in widget.work.changes)
      if (change.id != widget.change?.id) change,
  ];

  bool get _taken => _others.any((change) => change.month == _month);

  bool get _dirty {
    final change = widget.change;
    if (change == null) {
      return _amount.text.trim().isNotEmpty || _month != _initialMonth;
    }
    return parseDecimal(_amount.text) != change.amount ||
        _month != change.month;
  }

  String? _validate(String? text) {
    if (text == null || text.trim().isEmpty) return 'Enter the new rent';
    final amount = parseDecimal(text);
    if (amount == null) return 'Enter a number, like 9800';
    return amount > 0 ? null : 'Enter more than 0';
  }

  Future<void> _save() async {
    if (_saving || _taken || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref
        .read(rentActionsProvider)
        .saveChange(
          RentChange(
            id: widget.change?.id,
            uuid: _uuid,
            rentId: widget.work.rent.id!,
            month: _month,
            amount: parseDecimal(_amount.text)!,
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
    final today = ref.watch(todayProvider);
    final rent = widget.work.rent;
    final code = rent.currency.code;
    final amount = parseDecimal(_amount.text);
    final others = _others;
    // What the rent is from the month on without this change, and the
    // change after it, if any.
    final before = RentWork(
      rent: rent,
      changes: others,
      payments: const [],
    ).rentOf(_month);
    final next = others
        .where((change) => change.month.isAfter(_month))
        .firstOrNull;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(
            '${widget.change == null ? 'Change rent' : 'Edit change'} · '
            '${rent.name}',
          ),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                MonthField(
                  label: 'From',
                  month: _month,
                  first: rent.firstMonth.addMonths(1),
                  last: rent.lastMonth ?? YearMonth(today.year + 50, 12),
                  onChanged: (month) => setState(() => _month = month),
                  errorText: _taken
                      ? '${formats.longMonth(_month)} has a change already; '
                            'edit that one instead.'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _amount,
                  autofocus: widget.change == null,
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
                        'Rent per month (${formats.currencySymbol(code)})',
                  ),
                  validator: _validate,
                ),
                if (amount != null && amount > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'From ${formats.longMonth(_month)} on: '
                      '${formats.amount(amount, code)} a month instead of '
                      '${formats.amount(before, code)}'
                      '${next == null ? '' : ', until ${formats.longMonth(next.month)}'}.',
                      style: secondary,
                    ),
                  ),
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _saving || _taken ? null : _save,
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
