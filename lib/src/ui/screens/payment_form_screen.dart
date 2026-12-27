import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/projects/payment.dart';
import '../../models/projects/projects_math.dart';
import '../../models/shared/local_date.dart';
import '../../providers/projects/project_actions.dart';
import '../../providers/projects/projects_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/cents.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../theme/app_theme.dart';
import '../widgets/shared/archived_notice.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/date_field.dart';
import '../widgets/shared/empty_state.dart';

/// Adds a payment from [companyId] ([paymentId] null) or edits one: its
/// date, its amount, and the projects it goes to. By itself it goes to the
/// oldest that still owe; the user can tick others, in the order it pays
/// them. As you type and tick, the list shows which projects it reaches and
/// what each gets.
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
      return _missing(
        context,
        status == null ? "This company isn't here" : "This payment isn't here",
        'It may have been deleted.',
      );
    }
    if (payment != null) {
      if (status.archivedOf(payment).firstOrNull case final archived?) {
        return ArchivedNotice(
          project: archived,
          message: 'Unarchive it to change this payment.',
        );
      }
    }
    if (status.open.isEmpty) {
      return _missing(
        context,
        'Add a project first',
        'A payment belongs to the projects it pays, and '
            '${status.company.name} has no open one.',
      );
    }
    return _PaymentForm(status: status, payment: payment);
  }

  Widget _missing(BuildContext context, String title, String message) =>
      Scaffold(
        appBar: AppBar(title: const Text('Projects')),
        body: EmptyState(
          icon: Icons.search_off,
          title: title,
          message: message,
          action: FilledButton(
            onPressed: () => context.go('/projects'),
            child: const Text('Back to Projects'),
          ),
        ),
      );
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

  /// The projects ticked (by id), in the order they were: the ones the
  /// payment belongs to, when it's edited.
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

  /// The amount typed, to the cent (an edited payment's as it's saved until
  /// it changes); null while it isn't one.
  double? get _typed {
    final amount = parseDecimal(_amount.text);
    if (amount == null || amount == widget.payment?.amount) return amount;
    final cents = toCents(amount);
    return cents > 0 ? cents : null;
  }

  /// What each project gets, in the order the payment pays them. An edited
  /// payment's split stays as saved until its amount or its ticks change;
  /// then it's worked out anew.
  List<PaymentPart> get _parts {
    final amount = _typed;
    return widget.payment != null &&
            !_repicked &&
            amount == widget.payment!.amount
        ? _plan.saved
        : _plan.split(amount ?? 0, _picked);
  }

  /// [_parts] to save: the projects the payment reaches.
  List<PaymentProject> get _reached => [
    for (final part in _parts)
      if (part.amount > 0)
        PaymentProject(projectId: part.project.id!, amount: part.amount),
  ];

  bool get _dirty {
    final payment = widget.payment;
    if (payment == null) {
      return _amount.text.trim().isNotEmpty ||
          _date != _initialDate ||
          _picked.isNotEmpty;
    }
    return _typed != payment.amount ||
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
    return toCents(amount) > 0 ? null : 'Enter more than 0';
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
            amount: _typed!,
            projects: _reached,
          ),
        );
    if (mounted) context.pop();
  }

  Future<void> _confirmLeave() async {
    if (await confirmDiscard(context) && mounted) context.pop();
  }

  /// Where the payment goes, above the list: "Goes to the oldest first. Tap
  /// to choose yourself.", "App first, the rest to the oldest."
  String _where(PaymentPlan plan) {
    final names = [
      for (final id in _picked) ?widget.status.project(id)?.project.name,
    ];
    if (plan.nothingOwed) {
      return names.isEmpty
          ? 'Nothing is owed, so the newest is paid ahead. Tap to choose '
                'yourself.'
          : 'Nothing is owed, so ${names.first} is paid ahead.';
    }
    return names.isEmpty
        ? 'Goes to the oldest first. Tap to choose yourself.'
        : '${joinWithAnd(names)} first, the rest to the oldest.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final company = widget.status.company;
    final code = company.currency.code;
    final plan = _plan;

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
                  // It only closes the keyboard: the projects come next.
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Amount (${formats.currencySymbol(code)})',
                  ),
                  validator: _validate,
                ),
                const SizedBox(height: 16),
                Text(
                  _where(plan),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                _ProjectsCard(
                  choices: plan.choices,
                  parts: _parts,
                  picked: _picked,
                  hasAmount: _typed != null,
                  currency: code,
                  onTap: _toggle,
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

/// The projects a payment can go to, to tick in the order it pays them: the
/// ones it reaches with their place in that order (filled when ticked,
/// outlined when it goes to them by itself) and what each gets, the others
/// with what they owe. When the ticked ones use the payment up, only they
/// can still be tapped, to untick them.
class _ProjectsCard extends ConsumerWidget {
  const _ProjectsCard({
    required this.choices,
    required this.parts,
    required this.picked,
    required this.hasAmount,
    required this.currency,
    required this.onTap,
  });

  /// In start order, each with what it owes without the payment.
  final List<(ProjectStatus, double)> choices;

  /// The ticked ones, then the ones the payment reaches by itself.
  final List<PaymentPart> parts;

  /// The ticked ones (by id).
  final List<int> picked;

  /// Whether an amount is typed; until then nothing is reached.
  final bool hasAmount;
  final String currency;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = ref.watch(formatsProvider);
    final usedUp =
        hasAmount && picked.isNotEmpty && parts.every((part) => part.picked);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, (status, owed)) in choices.indexed) ...[
            if (index > 0) const Divider(height: 1),
            _tile(context, formats, status, owed, usedUp: usedUp),
          ],
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    Formats formats,
    ProjectStatus status,
    double owed, {
    required bool usedUp,
  }) {
    final id = status.project.id!;
    final ticked = picked.contains(id);
    final place = parts.indexWhere((part) => part.project.id == id);
    final enabled = ticked || !usedUp;
    return _ProjectTile(
      name: status.project.name,
      place: place < 0 ? null : place + 1,
      ticked: ticked,
      detail: place >= 0 && parts[place].amount > 0
          ? _gets(context, formats, parts[place])
          : ticked && hasAmount
          ? const TextSpan(text: 'Nothing left for it')
          : owed > 0
          ? TextSpan(
              text: '${formats.amount(owed, currency)} left',
              style: enabled
                  ? TextStyle(color: Theme.of(context).colorScheme.tertiary)
                  : null,
            )
          : TextSpan(text: status.price > 0 ? 'Paid in full' : 'No hours yet'),
      onTap: enabled ? () => onTap(id) : null,
    );
  }

  /// What [part]'s project gets, and how it stands then: "€2,950 · now paid
  /// in full", "€1,050 · €2,500 left", "€500 · €250 paid ahead".
  TextSpan _gets(BuildContext context, Formats formats, PaymentPart part) {
    final gain = FinanceColors.of(context).gain;
    final (state, color) = part.left > 0
        ? (
            '${formats.amount(part.left, currency)} left',
            Theme.of(context).colorScheme.tertiary,
          )
        : part.ahead > 0
        ? ('${formats.amount(part.ahead, currency)} paid ahead', gain)
        : ('now paid in full', gain);
    return TextSpan(
      text: formats.amount(part.amount, currency),
      children: [
        TextSpan(
          text: ' · $state',
          style: TextStyle(color: color),
        ),
      ],
    );
  }
}

class _ProjectTile extends StatelessWidget {
  const _ProjectTile({
    required this.name,
    required this.place,
    required this.ticked,
    required this.detail,
    required this.onTap,
  });

  final String name;

  /// Its place in the order the payment pays, from 1; null when it's
  /// neither ticked nor reached.
  final int? place;
  final bool ticked;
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
        checked: ticked,
        child: ListTile(
          enabled: onTap != null,
          onTap: onTap,
          visualDensity: VisualDensity.compact,
          tileColor: ticked
              ? scheme.primaryContainer.withValues(alpha: 0.5)
              : null,
          leading: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ticked ? scheme.primary : null,
              border: ticked
                  ? null
                  : Border.all(
                      width: 2,
                      color: place != null
                          ? scheme.primary
                          : onTap == null
                          ? scheme.outlineVariant
                          : scheme.outline,
                    ),
            ),
            child: place == null
                ? null
                : Text(
                    '$place',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: ticked ? scheme.onPrimary : scheme.primary,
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
