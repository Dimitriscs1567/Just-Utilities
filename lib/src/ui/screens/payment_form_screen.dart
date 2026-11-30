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
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../theme/app_theme.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/date_field.dart';
import '../widgets/shared/empty_state.dart';

/// Adds a payment from [companyId] ([paymentId] null) or edits one: its
/// date and amount, and, as you type, what it pays in start order.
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

  bool get _dirty {
    final payment = widget.payment;
    if (payment == null) {
      return _amount.text.trim().isNotEmpty || _date != _initialDate;
    }
    return parseDecimal(_amount.text) != payment.amount ||
        _date != payment.date;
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
    final company = widget.status.company;
    final code = company.currency.code;
    final amount = parseDecimal(_amount.text);
    final effect = amount == null || amount <= 0
        ? null
        : widget.status.effectOf(
            amount,
            replacing: widget.payment?.amount ?? 0,
          );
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
                  onFieldSubmitted: (_) => _save(),
                  decoration: InputDecoration(
                    labelText: 'Amount (${formats.currencySymbol(code)})',
                  ),
                  validator: _validate,
                ),
                if (effect != null &&
                    (effect.parts.isNotEmpty || effect.ahead > 0)) ...[
                  const SizedBox(height: 12),
                  Text('It pays, in start order:', style: secondary),
                  const SizedBox(height: 4),
                  for (final part in effect.parts)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text:
                                  '${part.project.name}: '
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
