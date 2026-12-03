import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/cars/cars_math.dart';
import '../../models/cars/km.dart';
import '../../models/cars/tyre_fitting.dart';
import '../../models/cars/tyre_set.dart';
import '../../models/shared/local_date.dart';
import '../../models/shared/year_month.dart';
import '../../providers/cars/car_actions.dart';
import '../../providers/cars/cars_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/ids.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/date_field.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/km_before_field.dart';

/// Adds a set of tyres to [carId]'s car ([tyreId] null) or edits one: its
/// kind, name, dimension and the km it had done before; a new set can be
/// fitted on a day too (with the km the car did that month before, when
/// it isn't the 1st). A new set of a kind that has one replaces it, which
/// moves to past tyres.
class TyreFormScreen extends ConsumerWidget {
  const TyreFormScreen({
    required this.carId,
    this.tyreId,
    this.kind,
    super.key,
  });

  final int carId;
  final int? tyreId;

  /// The kind a new set starts as.
  final TyreKind? kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figures = ref.watch(carsFiguresProvider);
    if (figures == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final work = figures.workOf(carId);
    final tyre = tyreId == null ? null : work?.tyreOf(tyreId!);
    if (work == null || (tyreId != null && tyre == null)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cars')),
        body: EmptyState(
          icon: Icons.search_off,
          title: work == null
              ? "This car isn't here"
              : "These tyres aren't here",
          message: 'They may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/cars'),
            child: const Text('Back to Cars'),
          ),
        ),
      );
    }
    return _TyreForm(work: work, tyre: tyre, kind: kind);
  }
}

class _TyreForm extends ConsumerStatefulWidget {
  const _TyreForm({required this.work, required this.tyre, this.kind});

  /// The car, with its tyres ([tyre] among them when editing).
  final CarWork work;

  /// Null for a new set.
  final TyreSet? tyre;
  final TyreKind? kind;

  @override
  ConsumerState<_TyreForm> createState() => _TyreFormState();
}

class _TyreFormState extends ConsumerState<_TyreForm> {
  final _formKey = GlobalKey<FormState>();
  late final TyreSet? _tyre = widget.tyre;
  late final _name = TextEditingController(text: _tyre?.name ?? '');
  late final _dimension = TextEditingController(text: _tyre?.dimension ?? '');
  late final _earlier = TextEditingController(
    text: (_tyre?.earlierKm ?? 0) > 0
        ? ref.read(formatsProvider).input(_tyre!.earlierKm)
        : '',
  );
  final _kmBefore = TextEditingController();
  late final String _uuid = _tyre?.uuid ?? newUuid();
  final String _fittingUuid = newUuid();
  late final TyreKind _initialKind =
      _tyre?.kind ??
      widget.kind ??
      TyreKind.values
          .where((kind) => !widget.work.current.containsKey(kind))
          .firstOrNull ??
      TyreKind.summer;
  late TyreKind _kind = _initialKind;
  LocalDate? _fitted;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final controller in [_name, _dimension, _earlier, _kmBefore]) {
      controller.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _dimension.dispose();
    _earlier.dispose();
    _kmBefore.dispose();
    super.dispose();
  }

  CarWork get _work => widget.work;

  /// The km it had done before: an empty field is 0.
  double? get _earlierKm =>
      _earlier.text.trim().isEmpty ? 0 : parseKm(_earlier.text);

  bool get _dirty {
    final tyre = _tyre;
    return _name.text.trim() != (tyre?.name ?? '') ||
        _dimension.text.trim() != (tyre?.dimension ?? '') ||
        _earlierKm != (tyre?.earlierKm ?? 0) ||
        _kind != _initialKind ||
        _fitted != null;
  }

  /// Whether a fitting on [_fitted] says the km before it: not on a month's
  /// 1st, nor on the day the car was bought.
  bool get _asksKmBefore =>
      _fitted != null && _fitted!.day != 1 && _fitted != _work.car.bought;

  bool get _dayTaken => _fitted != null && _work.fittingOn(_fitted!) != null;

  Future<void> _save() async {
    if (_saving || _dayTaken || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final actions = ref.read(carActionsProvider);
    final tyre = TyreSet(
      id: _tyre?.id,
      uuid: _uuid,
      carId: _work.car.id!,
      kind: _kind,
      name: _name.text.trim(),
      dimension: _dimension.text.trim(),
      earlierKm: _earlierKm!,
    );
    if (_tyre != null) {
      await actions.saveTyre(tyre);
    } else {
      final fitted = _fitted;
      final kmBefore = _asksKmBefore ? parseKm(_kmBefore.text)! : 0.0;
      await actions.addTyre(
        tyre,
        fitting: fitted == null
            ? null
            : (id) => TyreFitting(
                uuid: _fittingUuid,
                carId: tyre.carId,
                tyreId: id,
                date: fitted,
                kmBefore: kmBefore,
              ),
      );
    }
    if (mounted) context.pop();
  }

  Future<void> _confirmLeave() async {
    if (await confirmDiscard(context) && mounted) context.pop();
  }

  /// What adding it does to its kind's current set: "These replace the
  /// Michelin Primacy 4 (28,890 km), which move to past tyres."; null when
  /// its kind has none.
  String? _replaceLine() {
    if (_tyre != null) return null;
    final current = _work.current[_kind];
    if (current == null) return null;
    final formats = ref.read(formatsProvider);
    final firstFitted = _work.fittingsOf(current).firstOrNull?.date;
    final fitted = _fitted;
    final newer =
        fitted == null || (firstFitted != null && fitted.isAfter(firstFitted));
    return newer
        ? 'These replace the ${current.name} '
              '(${formats.km(_work.tyreKm(current))}), which move to past '
              'tyres.'
        : 'These go to past tyres, as the ${current.name} were first fitted '
              'later.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final today = ref.watch(todayProvider);
    final car = _work.car;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final replaceLine = _replaceLine();
    final fitted = _fitted;

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(_tyre == null ? 'Add tyres' : 'Edit tyres'),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                SegmentedButton<TyreKind>(
                  showSelectedIcon: false,
                  segments: [
                    for (final kind in TyreKind.values)
                      ButtonSegment(value: kind, label: Text(kind.title)),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (selected) =>
                      setState(() => _kind = selected.single),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _name,
                  autofocus: _tyre == null,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    hintText: 'Michelin Primacy 4',
                  ),
                  validator: (text) => text == null || text.trim().isEmpty
                      ? "Enter the tyres' name"
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _dimension,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Dimension',
                    hintText: '205/55 R16 91V',
                  ),
                  validator: (text) => text == null || text.trim().isEmpty
                      ? 'Enter their dimension, like 205/55 R16'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _earlier,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
                  ],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Already done (optional)',
                    suffixText: 'km',
                    helperText: 'Km they did before you added them here.',
                  ),
                  validator: (_) => _earlierKm == null
                      ? 'Enter a number with one decimal at most, like '
                            '12000.5'
                      : null,
                ),
                if (_tyre == null) ...[
                  const SizedBox(height: 16),
                  DateField(
                    label: 'Fitted on (optional)',
                    date: fitted,
                    first: car.bought,
                    last: today,
                    emptyText: 'Not fitted yet',
                    helperText:
                        "Leave it empty while they're in storage; Fit tyres "
                        'puts them on later.',
                    errorText: _dayTaken
                        ? '${formats.date(fitted!)} has a fitting already; '
                              'edit that one instead.'
                        : null,
                    onChanged: (date) => setState(() => _fitted = date),
                    onCleared: () => setState(() => _fitted = null),
                  ),
                  if (_asksKmBefore) ...[
                    const SizedBox(height: 16),
                    KmBeforeField(
                      controller: _kmBefore,
                      work: _work,
                      month: YearMonth.of(fitted!),
                      off: _work.onAt(fitted.addDays(-1)),
                      putOn: _kind,
                    ),
                  ],
                ],
                if (_tyre != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    "When they're on the car is in the Fittings list.",
                    style: secondary,
                  ),
                ],
                if (replaceLine != null) ...[
                  const SizedBox(height: 12),
                  Text(replaceLine, style: secondary),
                ],
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _saving || _dayTaken ? null : _save,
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
