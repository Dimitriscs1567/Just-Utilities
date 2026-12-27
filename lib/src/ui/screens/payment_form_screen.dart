import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/projects/payment.dart';
import '../../models/projects/project.dart';
import '../../models/projects/projects_math.dart';
import '../../models/shared/local_date.dart';
import '../../providers/projects/project_actions.dart';
import '../../providers/projects/projects_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../theme/app_theme.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/date_field.dart';
import '../widgets/shared/empty_state.dart';

/// Adds a payment from [companyId] ([paymentId] null) or edits one: its
/// date, its amount, and the projects it's for, ticked in the order it pays
/// them. As you type and tick it says what each gets, and what the rest of
/// the payment (all of it without a project) pays, oldest project first.
class PaymentFormScreen extends ConsumerWidget {
  const PaymentFormScreen({required this.companyId, this.paymentId, super.key});

  final int companyId;
  final int? paymentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figures = ref.watch(projectsFiguresProvider);
    if (figures == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final status = figures.companyStatus(companyId);
    final payment = status?.payments
        .where((payment) => payment.id == paymentId)
        .firstOrNull;
    if (status == null || (paymentId != null && payment == null)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Projects')),
        body: EmptyState(
          icon: Icons.search_off,
          title: status == null
              ? "This company isn't here"
              : "This payment isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/projects'),
            child: const Text('Back to Projects'),
          ),
        ),
      );
    }
    return _PaymentForm(status: status, payment: payment);
  }
}

class _PaymentForm extends ConsumerStatefulWidget {
  const _PaymentForm({required this.status, required this.payment});

  /// The company's status now (with [payment] when editing).
  final CompanyStatus status;

  /// Null for a new payment.
  final Payment? payment;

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

  /// The projects ticked (by id), in the order they were.
  late final List<int> _picked = [
    for (final part in widget.payment?.projects ?? const <PaymentProject>[])
      part.projectId,
  ];

  /// Whether a project was ticked or unticked since the form opened.
  bool _repicked = false;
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

  PaymentPlan get _plan => PaymentPlan(widget.status, uuid: _uuid);

  /// What each project ticked gets. An edited payment's split stays as
  /// saved until its amount or its ticks change; then it's worked out anew.
  List<PaymentProject> get _parts {
    final payment = widget.payment;
    final amount = parseDecimal(_amount.text);
    return payment != null && !_repicked && amount == payment.amount
        ? payment.projects
        : _plan.split(amount ?? 0, _picked);
  }

  /// [_parts] to save: without the projects the payment doesn't reach.
  List<PaymentProject> get _reached => [
    for (final part in _parts)
      if (part.amount > 0) part,
  ];

  bool get _dirty {
    final payment = widget.payment;
    if (payment == null) {
      return _amount.text.trim().isNotEmpty ||
          _date != _initialDate ||
          _picked.isNotEmpty;
    }
    return parseDecimal(_amount.text) != payment.amount ||
        _date != payment.date ||
        !PaymentProject.sameList(_reached, payment.projects);
  }

  /// Ticks the project [id], after the ones ticked already, or unticks it.
  void _toggle(int id) {
    // The keyboard would cover the list.
    FocusScope.of(context).unfocus();
    setState(() {
      _repicked = true;
      if (!_picked.remove(id)) _picked.add(id);
    });
  }

  String? _validate(String? text) {
    if (text == null || text.trim().isEmpty) return 'Enter the amount';
    final amount = parseDecimal(text);
    if (amount == null) return 'Enter a number, like 5000';
    return amount > 0 ? null : 'Enter more than 0';
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref
        .read(projectActionsProvider)
        .savePayment(
          Payment(
            id: widget.payment?.id,
            uuid: _uuid,
            companyId: widget.status.company.id!,
            date: _date,
            amount: parseDecimal(_amount.text)!,
            projects: _reached,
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
    final company = widget.status.company;
    final code = company.currency.code;
    final plan = _plan;
    final amount = parseDecimal(_amount.text);
    final effect = amount == null || amount <= 0
        ? null
        : plan.effectOf(amount, _parts);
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
            '${widget.payment == null ? 'New payment' : 'Edit payment'} · '
            '${company.name}',
          ),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                DateField(
                  label: 'Date',
                  date: _date,
                  last: ref.watch(todayProvider),
                  onChanged: (date) => setState(() => _date = date),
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
                  // With projects to tick, Done only closes the keyboard.
                  onFieldSubmitted: plan.choices.isEmpty
                      ? (_) => _save()
                      : null,
                  decoration: InputDecoration(
                    labelText: 'Amount (${formats.currencySymbol(code)})',
                  ),
                  validator: _validate,
                ),
                if (plan.choices.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'For (optional): tap in the order it pays',
                    style: secondary,
                  ),
                  const SizedBox(height: 6),
                  _ProjectsCard(
                    choices: plan.choices,
                    picked: _picked,
                    effect: effect,
                    currency: code,
                    onTap: _toggle,
                  ),
                ],
                if (effect != null &&
                    (effect.oldest.isNotEmpty || effect.ahead > 0)) ...[
                  const SizedBox(height: 12),
                  if (effect.oldest.isNotEmpty) ...[
                    Text(
                      _picked.isEmpty
                          ? 'Without a project, oldest first:'
                          : 'The other ${formats.amount(effect.rest, code)}, '
                                'oldest first:',
                      style: secondary,
                    ),
                    const SizedBox(height: 4),
                  ],
                  for (final part in effect.oldest)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text.rich(
                        TextSpan(
                          text: '${part.project.name}: ',
                          children: [_paid(context, formats, part, code)],
                        ),
                      ),
                    ),
                  if (effect.ahead > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '${formats.amount(effect.ahead, code)} paid ahead, '
                        'for the next hours',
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

/// What [part]'s project gets and still owes after it: "€2,950 · now paid
/// in full", "€1,050 · €2,500 left".
TextSpan _paid(
  BuildContext context,
  Formats formats,
  PaymentPart part,
  String currency,
) => TextSpan(
  text: formats.amount(part.amount, currency),
  children: [
    if (part.left > 0)
      TextSpan(
        text: ' · ${formats.amount(part.left, currency)} left',
        style: TextStyle(color: Theme.of(context).colorScheme.tertiary),
      )
    else
      TextSpan(
        text: ' · now paid in full',
        style: TextStyle(color: FinanceColors.of(context).gain),
      ),
  ],
);

/// The projects a payment can be for, to tick in the order it pays them:
/// each with what it has left or, once ticked, its place in the order and
/// what it gets. When the payment is used up, only the ticked ones can
/// still be tapped, to untick them.
class _ProjectsCard extends ConsumerWidget {
  const _ProjectsCard({
    required this.choices,
    required this.picked,
    required this.effect,
    required this.currency,
    required this.onTap,
  });

  /// In start order, each with what it has left for the payment.
  final List<(Project, double)> choices;

  /// The ticked ones (by id), in the order they were.
  final List<int> picked;

  /// Null until there's an amount.
  final PaymentEffect? effect;
  final String currency;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = ref.watch(formatsProvider);
    final scheme = Theme.of(context).colorScheme;
    final effect = this.effect;
    final parts = {
      for (final part in effect?.picked ?? const <PaymentPart>[])
        part.project.id: part,
    };
    final usedUp = effect != null && effect.rest <= 0;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, (project, left)) in choices.indexed) ...[
            if (index > 0) const Divider(height: 1),
            _ProjectTile(
              name: project.name,
              place: switch (picked.indexOf(project.id!)) {
                -1 => null,
                final index => index + 1,
              },
              detail: switch (parts[project.id]) {
                final part? when part.amount > 0 => _paid(
                  context,
                  formats,
                  part,
                  currency,
                ),
                _? => const TextSpan(text: 'Nothing left for it'),
                null when left > 0 => TextSpan(
                  text: '${formats.amount(left, currency)} left',
                  style: usedUp ? null : TextStyle(color: scheme.tertiary),
                ),
                null => const TextSpan(text: 'Nothing left to pay'),
              },
              onTap: picked.contains(project.id) || (left > 0 && !usedUp)
                  ? () => onTap(project.id!)
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProjectTile extends StatelessWidget {
  const _ProjectTile({
    required this.name,
    required this.place,
    required this.detail,
    required this.onTap,
  });

  final String name;

  /// Its place in the order the payment pays, from 1; null when it isn't
  /// ticked.
  final int? place;
  final TextSpan detail;

  /// Null when it can't be ticked.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final place = this.place;
    return MergeSemantics(
      child: Semantics(
        checked: place != null,
        child: ListTile(
          enabled: onTap != null,
          onTap: onTap,
          visualDensity: VisualDensity.compact,
          tileColor: place == null
              ? null
              : scheme.primaryContainer.withValues(alpha: 0.5),
          leading: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: place == null ? null : scheme.primary,
              border: place == null
                  ? Border.all(
                      width: 2,
                      color: onTap == null
                          ? scheme.outlineVariant
                          : scheme.outline,
                    )
                  : null,
            ),
            child: place == null
                ? null
                : Text(
                    '$place',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onPrimary,
                    ),
                  ),
          ),
          title: Text(name),
          subtitle: Text.rich(detail),
        ),
      ),
    );
  }
}
