import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/projects/company.dart';
import '../../models/shared/finance_currency.dart';
import '../../providers/projects/project_actions.dart';
import '../../providers/projects/projects_providers.dart';
import '../../utils/ids.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/currency_switch.dart';
import '../widgets/shared/empty_state.dart';

/// Adds a company ([companyId] null) or edits one: its name and currency.
class CompanyFormScreen extends ConsumerWidget {
  const CompanyFormScreen({this.companyId, super.key});

  final int? companyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = companyId;
    if (id == null) return const _CompanyForm(company: null);
    final companies = ref.watch(companiesProvider).value;
    if (companies == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final company = companies.where((c) => c.id == id).firstOrNull;
    if (company == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Projects')),
        body: EmptyState(
          icon: Icons.search_off,
          title: "This company isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/projects'),
            child: const Text('Back to Projects'),
          ),
        ),
      );
    }
    return _CompanyForm(company: company);
  }
}

class _CompanyForm extends ConsumerStatefulWidget {
  const _CompanyForm({required this.company});

  final Company? company;

  @override
  ConsumerState<_CompanyForm> createState() => _CompanyFormState();
}

class _CompanyFormState extends ConsumerState<_CompanyForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.company?.name ?? '');
  late final String _uuid = widget.company?.uuid ?? newUuid();
  late final FinanceCurrency _initialCurrency =
      widget.company?.currency ?? ref.read(projectsCurrencyProvider);
  late FinanceCurrency _currency = _initialCurrency;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _name.text.trim() != (widget.company?.name ?? '') ||
      _currency != _initialCurrency;

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final router = GoRouter.of(context);
    final saved = await ref
        .read(projectActionsProvider)
        .saveCompany(
          Company(
            id: widget.company?.id,
            uuid: _uuid,
            name: _name.text.trim(),
            currency: _currency,
          ),
        );
    if (!mounted) return;
    // A new company opens, as its projects come next.
    if (widget.company == null) {
      router.go('/projects/companies/${saved.id}');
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
    final company = widget.company;
    final name = _name.text.trim().isEmpty ? 'its' : "${_name.text.trim()}'s";
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(company == null ? 'New company' : 'Edit company'),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                TextFormField(
                  controller: _name,
                  autofocus: company == null,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (text) => text == null || text.trim().isEmpty
                      ? 'Enter a name'
                      : null,
                ),
                const SizedBox(height: 16),
                CurrencySwitch(
                  currency: _currency,
                  onChanged: (currency) => setState(() => _currency = currency),
                ),
                const SizedBox(height: 8),
                Text(
                  company != null && _currency != company.currency
                      ? 'Changing it relabels $name rates, prices and '
                            'payments; nothing is converted.'
                      : "Its projects' rates and prices and its payments "
                            'are in this currency.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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
