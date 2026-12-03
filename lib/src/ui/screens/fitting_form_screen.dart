import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/cars/car_km.dart';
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
import '../widgets/car_screen/car_deletes.dart' show sharesLine;
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/date_field.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/km_before_field.dart';

/// Fits one of [carId]'s current sets of tyres on a day ([fittingId] null),
/// or edits a fitting: the set and the day, and, when the day isn't a
/// month's 1st, the km the car did that month before it, on the set that
/// came off. As you type it says how the month's km are shared.
class FittingFormScreen extends ConsumerWidget {
  const FittingFormScreen({required this.carId, this.fittingId, super.key});

  final int carId;
  final int? fittingId;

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
    final fitting = work?.fittings
        .where((fitting) => fitting.id == fittingId)
        .firstOrNull;
    if (work == null || (fittingId != null && fitting == null)) {
      return _message(
        context,
        work == null ? "This car isn't here" : "This fitting isn't here",
        'It may have been deleted.',
        action: FilledButton(
          onPressed: () => context.go('/cars'),
          child: const Text('Back to Cars'),
        ),
      );
    }
    if (fitting == null && work.current.isEmpty) {
      return _message(
        context,
        'Add tyres first',
        'Fitting puts one of the sets of ${work.car.name} on.',
        action: FilledButton(
          onPressed: () => context.go('/cars/$carId/tyres/new'),
          child: const Text('Add tyres'),
        ),
      );
    }
    return _FittingForm(work: work, fitting: fitting);
  }

  Widget _message(
    BuildContext context,
    String title,
    String message, {
    required Widget action,
  }) => Scaffold(
    appBar: AppBar(title: const Text('Cars')),
    body: EmptyState(
      icon: Icons.search_off,
      title: title,
      message: message,
      action: action,
    ),
  );
}

class _FittingForm extends ConsumerStatefulWidget {
  const _FittingForm({required this.work, required this.fitting});

  /// The car, with its fittings ([fitting] among them when editing).
  final CarWork work;

  /// Null for a new fitting.
  final TyreFitting? fitting;

  @override
  ConsumerState<_FittingForm> createState() => _FittingFormState();
}

class _FittingFormState extends ConsumerState<_FittingForm> {
  final _formKey = GlobalKey<FormState>();
  late final _kmBefore = TextEditingController(
    text: (widget.fitting?.kmBefore ?? 0) > 0
        ? ref.read(formatsProvider).input(widget.fitting!.kmBefore)
        : (widget.fitting == null ? '' : '0'),
  );
  late final String _uuid = widget.fitting?.uuid ?? newUuid();
  late final LocalDate _initialDate =
      widget.fitting?.date ?? ref.read(todayProvider);
  late LocalDate _date = _initialDate;
  late final int _initialTyre = widget.fitting?.tyreId ?? _firstPick();
  late int _tyreId = _initialTyre;
  bool _saving = false;

  /// The set a new fitting starts on: a current set that isn't on today
  /// (summer, winter, then all-year), else the first current one.
  int _firstPick() {
    final work = widget.work;
    final on = work.onAt(ref.read(todayProvider));
    final current = [for (final kind in TyreKind.values) ?work.current[kind]];
    return (current.where((tyre) => tyre.id != on?.id).firstOrNull ??
            current.first)
        .id!;
  }

  @override
  void initState() {
    super.initState();
    _kmBefore.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _kmBefore.dispose();
    super.dispose();
  }

  /// The car without this fitting.
  late final CarWork _others = CarWork(
    car: widget.work.car,
    km: widget.work.km,
    tyres: widget.work.tyres,
    fittings: [
      for (final fitting in widget.work.fittings)
        if (fitting.id != widget.fitting?.id) fitting,
    ],
  );

  /// The sets it can put on: the current ones, and the edited fitting's
  /// own.
  List<TyreSet> get _choices => [
    for (final tyre in widget.work.tyres)
      if (widget.work.isCurrent(tyre) || tyre.id == widget.fitting?.tyreId)
        tyre,
  ]..sort((a, b) => a.kind.index - b.kind.index);

  TyreSet get _tyre => widget.work.tyreOf(_tyreId)!;

  /// The set it takes off.
  TyreSet? get _off => _others.onAt(_date.addDays(-1));

  bool get _dayTaken => _others.fittingOn(_date) != null;

  bool get _alreadyOn => _off?.id == _tyreId;

  bool get _asksKmBefore => _date.day != 1 && _date != widget.work.car.bought;

  bool get _dirty {
    final fitting = widget.fitting;
    final kmBefore = parseKm(_kmBefore.text);
    if (fitting == null) {
      return _kmBefore.text.trim().isNotEmpty ||
          _date != _initialDate ||
          _tyreId != _initialTyre;
    }
    return _date != fitting.date ||
        _tyreId != fitting.tyreId ||
        (_asksKmBefore && kmBefore != fitting.kmBefore);
  }

  TyreFitting _fitting(double kmBefore) => TyreFitting(
    id: widget.fitting?.id,
    uuid: _uuid,
    carId: widget.work.car.id!,
    tyreId: _tyreId,
    date: _date,
    kmBefore: _asksKmBefore ? kmBefore : 0,
  );

  Future<void> _save() async {
    if (_saving ||
        _dayTaken ||
        _alreadyOn ||
        !_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _saving = true);
    final kmBefore = parseKm(_kmBefore.text) ?? 0;
    await ref.read(carActionsProvider).saveFitting(_fitting(kmBefore));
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
    final car = widget.work.car;
    final month = YearMonth.of(_date);
    final monthKm = widget.work.entryOf(month)?.km;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    // How the month's km are shared with this fitting, once it has km.
    String? monthLine;
    if (monthKm != null && !_dayTaken && !_alreadyOn) {
      final kmBefore = parseKm(_kmBefore.text) ?? 0;
      final shares = CarWork(
        car: car,
        km: <CarKm>[...widget.work.km],
        tyres: widget.work.tyres,
        fittings: [..._others.fittings, _fitting(kmBefore)],
      ).sharesOf(month);
      final line = sharesLine(formats, shares);
      monthLine =
          '${formats.longMonthName(month)}: ${formats.km(monthKm)}'
          '${line.isEmpty ? '' : ' · ${line[0].toLowerCase()}${line.substring(1)}'}';
    }

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(widget.fitting == null ? 'Fit tyres' : 'Edit fitting'),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: _tyreId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Tyres',
                    helperText: _tyre.dimension,
                    errorText: _alreadyOn
                        ? 'The ${_tyre.name} are on the car then already.'
                        : null,
                    errorMaxLines: 2,
                  ),
                  items: [
                    for (final tyre in _choices)
                      DropdownMenuItem(
                        value: tyre.id,
                        child: Text(
                          '${tyre.kind.title} · ${tyre.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) setState(() => _tyreId = id);
                  },
                ),
                const SizedBox(height: 16),
                DateField(
                  label: 'Date',
                  date: _date,
                  first: car.bought,
                  last: today,
                  errorText: _dayTaken
                      ? '${formats.date(_date)} has a fitting already; edit '
                            'that one instead.'
                      : null,
                  onChanged: (date) => setState(() => _date = date),
                ),
                if (_asksKmBefore) ...[
                  const SizedBox(height: 16),
                  KmBeforeField(
                    controller: _kmBefore,
                    work: widget.work,
                    month: month,
                    off: _off,
                    putOn: _tyre.kind,
                    exceptFitting: widget.fitting?.id,
                  ),
                ],
                if (monthLine != null) ...[
                  const SizedBox(height: 12),
                  Text(monthLine, style: secondary),
                ],
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _saving || _dayTaken || _alreadyOn
                        ? null
                        : _save,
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
