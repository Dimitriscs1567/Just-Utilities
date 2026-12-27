import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/projects/company.dart';
import '../../models/projects/project.dart';
import '../../models/projects/projects_math.dart';
import '../../models/shared/local_date.dart';
import '../../providers/projects/project_actions.dart';
import '../../providers/projects/projects_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../widgets/shared/archived_notice.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/date_field.dart';
import '../widgets/shared/empty_state.dart';

/// Adds a project to [companyId] ([projectId] null) or edits one: its
/// company, name, start date, and its rate per hour or fixed price. One
/// that's edited into another company says what moves with it.
class ProjectFormScreen extends ConsumerWidget {
  const ProjectFormScreen({this.companyId, this.projectId, super.key});

  final int? companyId;
  final int? projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figures = ref.watch(projectsFiguresProvider);
    if (figures == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final companies = [for (final work in figures.work) work.company];
    final id = projectId;
    final found = id == null ? null : figures.projectStatus(id);
    if (id != null && found == null) {
      return _missing(context, "This project isn't here");
    }
    if (found != null && found.$2.project.isArchived) {
      return ArchivedNotice(
        project: found.$2.project,
        message: 'Unarchive it to change it.',
      );
    }
    if (companies.isEmpty) {
      return _missing(context, 'Add a company first');
    }
    return _ProjectForm(
      status: found?.$2,
      companies: companies,
      companyId: found?.$1.company.id ?? companyId ?? companies.first.id!,
    );
  }

  Widget _missing(BuildContext context, String title) => Scaffold(
    appBar: AppBar(title: const Text('Projects')),
    body: EmptyState(
      icon: Icons.search_off,
      title: title,
      message: 'A project belongs to a company.',
      action: FilledButton(
        onPressed: () => context.go('/projects'),
        child: const Text('Back to Projects'),
      ),
    ),
  );
}

class _ProjectForm extends ConsumerStatefulWidget {
  const _ProjectForm({
    required this.status,
    required this.companies,
    required this.companyId,
  });

  /// The project as it is now; null for a new one.
  final ProjectStatus? status;
  final List<Company> companies;
  final int companyId;

  Project? get project => status?.project;

  @override
  ConsumerState<_ProjectForm> createState() => _ProjectFormState();
}

class _ProjectFormState extends ConsumerState<_ProjectForm> {
  final _formKey = GlobalKey<FormState>();
  late final Formats _formats = ref.read(formatsProvider);
  late final _name = TextEditingController(text: widget.project?.name ?? '');
  late final _rate = TextEditingController(
    text: switch (widget.project?.rate) {
      final rate? => _formats.input(rate),
      null => '',
    },
  );
  late final _price = TextEditingController(
    text: switch (widget.project?.fixedPrice) {
      final price? => _formats.input(price),
      null => '',
    },
  );
  late final String _uuid = widget.project?.uuid ?? newUuid();
  late final LocalDate _initialStart =
      widget.project?.start ?? ref.read(todayProvider);
  late LocalDate _start = _initialStart;
  late int _companyId = widget.companyId;
  late bool _hourly = widget.project?.hourly ?? true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final controller in [_name, _rate, _price]) {
      controller.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _price.dispose();
    super.dispose();
  }

  Company get _company =>
      widget.companies.firstWhere((company) => company.id == _companyId);

  /// What moves along when another company is picked for a project that has
  /// hours or payments: "Its 12 lines of hours and the €6,000 paid for it
  /// move with it." Null when nothing does.
  String? get _moves {
    final status = widget.status;
    if (status == null || _companyId == status.project.companyId) return null;
    final from = widget.companies.firstWhere(
      (company) => company.id == status.project.companyId,
    );
    final lines = status.entries.length;
    final paid = _formats.amount(status.paid, from.currency.code);
    if (lines == 0 && status.paid <= 0) return null;
    final what = [
      if (lines > 0)
        'its ${_formats.count(lines, 'line of hours', 'lines of hours')}',
      if (status.paid > 0) 'the $paid paid for it',
    ];
    final subject = what.join(' and ');
    final several = lines > 1 || what.length > 1;
    final symbol = _formats.currencySymbol(_company.currency.code);
    return [
      '${subject[0].toUpperCase()}${subject.substring(1)} '
          '${several ? 'move' : 'moves'} with it.',
      if (from.currency != _company.currency)
        'The amounts become $symbol; nothing is converted.',
    ].join(' ');
  }

  bool get _dirty {
    final project = widget.project;
    if (project == null) {
      return _name.text.trim().isNotEmpty ||
          _rate.text.trim().isNotEmpty ||
          _price.text.trim().isNotEmpty ||
          _start != _initialStart ||
          _companyId != widget.companyId;
    }
    return _name.text.trim() != project.name ||
        _start != project.start ||
        _companyId != project.companyId ||
        _hourly != project.hourly ||
        (_hourly
            ? parseDecimal(_rate.text) != project.rate
            : parseDecimal(_price.text) != project.fixedPrice);
  }

  String? _positive(String? text, String empty) {
    if (text == null || text.trim().isEmpty) return empty;
    final value = parseDecimal(text);
    if (value == null) return 'Enter a number, like 50';
    return value > 0 ? null : 'Enter more than 0';
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref
        .read(projectActionsProvider)
        .saveProject(
          Project(
            id: widget.project?.id,
            uuid: _uuid,
            companyId: _companyId,
            name: _name.text.trim(),
            start: _start,
            rate: _hourly ? parseDecimal(_rate.text) : null,
            fixedPrice: _hourly ? null : parseDecimal(_price.text),
            archived: widget.project?.archived,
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
    final company = _company;
    final code = company.currency.code;
    final symbol = formats.currencySymbol(code);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    const keyboard = TextInputType.numberWithOptions(decimal: true);
    final numbers = [FilteringTextInputFormatter.allow(RegExp(r"[0-9.,\s']"))];
    final rate = parseDecimal(_rate.text);
    final hours = widget.status?.hours ?? 0;

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(widget.project == null ? 'New project' : 'Edit project'),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: _companyId,
                  decoration: InputDecoration(
                    labelText: 'Company',
                    helperText: _moves,
                    helperMaxLines: 4,
                  ),
                  items: [
                    for (final company in widget.companies)
                      DropdownMenuItem(
                        value: company.id,
                        child: Text(company.name),
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) setState(() => _companyId = id);
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _name,
                  autofocus: widget.project == null,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (text) => text == null || text.trim().isEmpty
                      ? 'Enter a name'
                      : null,
                ),
                const SizedBox(height: 16),
                DateField(
                  label: 'Start date',
                  date: _start,
                  last: ref.watch(todayProvider),
                  helperText:
                      'A payment goes to the oldest projects first, unless you '
                      'choose.',
                  onChanged: (date) => setState(() => _start = date),
                ),
                const SizedBox(height: 16),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('By the hour')),
                    ButtonSegment(value: false, label: Text('Fixed price')),
                  ],
                  selected: {_hourly},
                  onSelectionChanged: (selected) =>
                      setState(() => _hourly = selected.single),
                ),
                const SizedBox(height: 16),
                if (_hourly)
                  TextFormField(
                    key: const ValueKey('rate'),
                    controller: _rate,
                    keyboardType: keyboard,
                    inputFormatters: numbers,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _save(),
                    decoration: InputDecoration(
                      labelText: 'Rate per hour ($symbol)',
                      helperText: "In ${company.name}'s currency, $code",
                    ),
                    validator: (text) => _positive(text, 'Enter the rate'),
                  )
                else
                  TextFormField(
                    key: const ValueKey('price'),
                    controller: _price,
                    keyboardType: keyboard,
                    inputFormatters: numbers,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _save(),
                    decoration: InputDecoration(
                      labelText: 'Price ($symbol)',
                      helperText:
                          "In ${company.name}'s currency, $code. Its hours "
                          "don't change it.",
                      helperMaxLines: 2,
                    ),
                    validator: (text) => _positive(text, 'Enter the price'),
                  ),
                if (_hourly && hours > 0 && rate != null && rate > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${formats.hours(hours)} logged · '
                      '${formats.amount(hours * rate, code)}',
                      style: secondary,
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
