import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/projects/company.dart';
import '../../models/projects/hours_entry.dart';
import '../../models/projects/project.dart';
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

/// Logs hours ([entryId] null) or edits a line of them: the project (an open
/// one), the date, the hours and what was worked on. A new line is on
/// [projectId], else on the project of the latest hours (of [companyId]'s
/// projects when given).
class HoursFormScreen extends ConsumerWidget {
  const HoursFormScreen({
    this.companyId,
    this.projectId,
    this.entryId,
    super.key,
  });

  final int? companyId;
  final int? projectId;
  final int? entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figures = ref.watch(projectsFiguresProvider);
    if (figures == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    HoursEntry? entry;
    // The archived project the hours are on, or would be.
    Project? archived;
    final open = <(Project, Company)>[];
    for (final work in figures.work) {
      for (final project in work.projects) {
        final line = work
            .entriesOf(project)
            .where((line) => line.id == entryId)
            .firstOrNull;
        entry ??= line;
        if (!project.isArchived) {
          open.add((project, work.company));
        } else if (line != null ||
            (entryId == null && project.id == projectId)) {
          archived = project;
        }
      }
    }
    if (entryId != null && entry == null) {
      return _missing(
        context,
        "These hours aren't here",
        'They may have '
            'been deleted.',
      );
    }
    if (archived != null) {
      return ArchivedNotice(
        project: archived,
        message: entry == null
            ? 'Unarchive it to log hours on it.'
            : 'Unarchive it to change its hours.',
      );
    }
    if (open.isEmpty) {
      return _missing(
        context,
        'Add a project first',
        'Hours are logged on an open project.',
      );
    }
    final project =
        entry?.projectId ??
        projectId ??
        figures.lastLogged(companyId: companyId)?.id ??
        figures.lastLogged()!.id!;
    return _HoursForm(entry: entry, projects: open, projectId: project);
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

class _HoursForm extends ConsumerStatefulWidget {
  const _HoursForm({
    required this.entry,
    required this.projects,
    required this.projectId,
  });

  /// Null for new hours.
  final HoursEntry? entry;

  /// Every open project, with its company, in the companies' order.
  final List<(Project, Company)> projects;
  final int projectId;

  @override
  ConsumerState<_HoursForm> createState() => _HoursFormState();
}

class _HoursFormState extends ConsumerState<_HoursForm> {
  final _formKey = GlobalKey<FormState>();
  late final _hours = TextEditingController(
    text: switch (widget.entry?.hours) {
      final hours? => ref.read(formatsProvider).input(hours),
      null => '',
    },
  );
  late final _task = TextEditingController(text: widget.entry?.task ?? '');
  late final String _uuid = widget.entry?.uuid ?? newUuid();
  late final LocalDate _initialDate =
      widget.entry?.date ?? ref.read(todayProvider);
  late LocalDate _date = _initialDate;
  late int _projectId = widget.projectId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _hours.addListener(() => setState(() {}));
    _task.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _hours.dispose();
    _task.dispose();
    super.dispose();
  }

  (Project, Company) get _selected => widget.projects.firstWhere(
    (item) => item.$1.id == _projectId,
    orElse: () => widget.projects.first,
  );

  bool get _dirty {
    final entry = widget.entry;
    if (entry == null) {
      return _hours.text.trim().isNotEmpty ||
          _task.text.trim().isNotEmpty ||
          _date != _initialDate ||
          _projectId != widget.projectId;
    }
    return parseDecimal(_hours.text) != entry.hours ||
        _task.text.trim() != entry.task ||
        _date != entry.date ||
        _projectId != entry.projectId;
  }

  String? _validateHours(String? text) {
    if (text == null || text.trim().isEmpty) return 'Enter the hours';
    final hours = parseDecimal(text);
    if (hours == null) return 'Enter a number, like 1.5';
    if (hours <= 0) return 'Enter more than 0';
    return hours > 24 ? 'A day has 24 hours' : null;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref
        .read(projectActionsProvider)
        .saveHours(
          HoursEntry(
            id: widget.entry?.id,
            uuid: _uuid,
            projectId: _selected.$1.id!,
            date: _date,
            hours: parseDecimal(_hours.text)!,
            task: _task.text.trim(),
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
    final (project, company) = _selected;
    final code = company.currency.code;
    final companies = {for (final (_, company) in widget.projects) company.id};
    final hours = parseDecimal(_hours.text);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final rate = project.rate;
    final billing = rate == null
        ? '${company.name} · fixed price'
        : '${company.name} · ${formats.amount(rate, code)}/h';

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(widget.entry == null ? 'Log hours' : 'Edit hours'),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: project.id,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Project',
                    helperText: billing,
                  ),
                  items: [
                    for (final (project, company) in widget.projects)
                      DropdownMenuItem(
                        value: project.id,
                        child: Text(
                          companies.length > 1
                              ? '${project.name} · ${company.name}'
                              : project.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) setState(() => _projectId = id);
                  },
                ),
                const SizedBox(height: 16),
                DateField(
                  label: 'Date',
                  date: _date,
                  last: ref.watch(todayProvider),
                  onChanged: (date) => setState(() => _date = date),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _hours,
                  autofocus: widget.entry == null,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
                  ],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Hours'),
                  validator: _validateHours,
                ),
                if (hours != null && hours > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      rate == null
                          ? '${formats.hours(hours)} on a fixed price: they '
                                "don't change it"
                          : '${formats.hours(hours)} × '
                                '${formats.amount(rate, code)}/h = '
                                '${formats.amount(hours * rate, code)}',
                      style: secondary,
                    ),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _task,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  decoration: const InputDecoration(
                    labelText: 'What you worked on',
                    hintText: 'Deploy website',
                  ),
                  validator: (text) => text == null || text.trim().isEmpty
                      ? 'Enter what you worked on'
                      : null,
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
