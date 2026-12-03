import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/cars/car_km.dart';
import '../../models/cars/cars_math.dart';
import '../../models/cars/km.dart';
import '../../models/shared/year_month.dart';
import '../../providers/cars/car_actions.dart';
import '../../providers/cars/cars_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../utils/ids.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/month_field.dart';

/// Adds a month of km ([kmId] null) or edits one: its car, month and km,
/// and, as you type, the tyres they count for (shared out when the tyres
/// changed in the month). A new month is for [carId], else for the car of
/// the latest month added.
class CarKmFormScreen extends ConsumerWidget {
  const CarKmFormScreen({this.carId, this.kmId, super.key});

  final int? carId;
  final int? kmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figures = ref.watch(carsFiguresProvider);
    if (figures == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final carId = this.carId;
    final work = carId == null ? null : figures.workOf(carId);
    if (carId != null && work == null) {
      return _message(
        context,
        "This car isn't here",
        'It may have been deleted.',
      );
    }
    final entry = work?.km.where((entry) => entry.id == kmId).firstOrNull;
    if (kmId != null && entry == null) {
      return _message(
        context,
        "This month isn't here",
        'It may have been deleted.',
      );
    }
    final initial = carId ?? figures.lastDriven?.id;
    if (initial == null) {
      return _message(context, 'Add a car first', 'Kilometers are for a car.');
    }
    return _KmForm(works: figures.work, entry: entry, carId: initial);
  }

  Widget _message(BuildContext context, String title, String message) =>
      Scaffold(
        appBar: AppBar(title: const Text('Cars')),
        body: EmptyState(
          icon: Icons.search_off,
          title: title,
          message: message,
          action: FilledButton(
            onPressed: () => context.go('/cars'),
            child: const Text('Back to Cars'),
          ),
        ),
      );
}

class _KmForm extends ConsumerStatefulWidget {
  const _KmForm({
    required this.works,
    required this.entry,
    required this.carId,
  });

  /// Every car (with [entry] when editing).
  final List<CarWork> works;

  /// Null for a new month.
  final CarKm? entry;

  /// The car it starts on.
  final int carId;

  @override
  ConsumerState<_KmForm> createState() => _KmFormState();
}

class _KmFormState extends ConsumerState<_KmForm> {
  final _formKey = GlobalKey<FormState>();
  late final _km = TextEditingController(
    text: switch (widget.entry) {
      null => '',
      final entry => ref.read(formatsProvider).input(entry.km),
    },
  );
  late final String _uuid = widget.entry?.uuid ?? newUuid();
  late int _carId = widget.carId;
  late final YearMonth _initialMonth =
      widget.entry?.month ?? _work.nextMonth(ref.read(todayProvider));
  late YearMonth _month = _initialMonth;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _km.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _km.dispose();
    super.dispose();
  }

  CarWork get _work => widget.works.firstWhere(
    (work) => work.car.id == _carId,
    orElse: () => widget.works.first,
  );

  /// The car's other months (all of them for a new one).
  List<CarKm> get _others => [
    for (final entry in _work.km)
      if (entry.id != widget.entry?.id) entry,
  ];

  bool get _taken => _others.any((entry) => entry.month == _month);

  bool get _beforeBought => _month.isBefore(YearMonth.of(_work.car.bought));

  bool get _dirty {
    final entry = widget.entry;
    if (entry == null) {
      return _km.text.trim().isNotEmpty ||
          _month != _initialMonth ||
          _carId != widget.carId;
    }
    return parseKm(_km.text) != entry.km ||
        _month != entry.month ||
        _carId != entry.carId;
  }

  String? _validate(String? text) {
    if (text == null || text.trim().isEmpty) return 'Enter the km';
    final km = parseKm(text);
    if (km == null) {
      return 'Enter a number with one decimal at most, like 1250.5';
    }
    final before = _work.kmBeforeIn(_month);
    if (km >= before) return null;
    final formats = ref.read(formatsProvider);
    final fittings = [
      for (final fitting in _work.fittingsIn(_month))
        if (fitting.kmBefore > 0) fitting,
    ];
    final month = formats.longMonthName(_month);
    if (fittings.length == 1) {
      final fitting = fittings.single;
      final off = _work.before(fitting);
      return "$month's km can't be less than the "
          '${formats.km(fitting.kmBefore)} '
          '${off == null ? 'done' : 'the ${off.kind.label} tyres did'} '
          'before ${formats.dayMonth(fitting.date)}.';
    }
    return "$month's km can't be less than the ${formats.km(before)} its "
        'fittings say were done before them.';
  }

  Future<void> _save() async {
    if (_saving ||
        _taken ||
        _beforeBought ||
        !_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _saving = true);
    await ref
        .read(carActionsProvider)
        .saveKm(
          CarKm(
            id: widget.entry?.id,
            uuid: _uuid,
            carId: _carId,
            month: _month,
            km: parseKm(_km.text)!,
          ),
        );
    if (mounted) context.pop();
  }

  Future<void> _confirmLeave() async {
    if (await confirmDiscard(context) && mounted) context.pop();
  }

  /// What the tyres did of [km] in the month: "Summer tyres 940 km before
  /// 28 Oct · winter tyres 450 km", "On the winter tyres (Nokian
  /// Hakkapeliitta R5)"; null when no tyres are known then.
  String? _tyresLine(double? km) {
    final formats = ref.read(formatsProvider);
    final work = _work;
    final shares = CarWork(
      car: work.car,
      km: [
        ..._others,
        CarKm(uuid: _uuid, carId: _carId, month: _month, km: km ?? 0),
      ],
      tyres: work.tyres,
      fittings: work.fittings,
    ).sharesOf(_month);
    // One set all month (or from the car's first fitting in it): its name.
    if (shares.length < 2 &&
        !work.fittingsIn(_month).any((fitting) => fitting.kmBefore > 0)) {
      final tyre = shares.isEmpty
          ? work.onAt(_month.lastDay)
          : shares.single.tyre;
      return tyre == null
          ? null
          : 'On the ${tyre.kind.label} tyres (${tyre.name})';
    }
    if (shares.isEmpty) return null;
    final line = [
      for (final share in shares)
        [
          '${share.tyre?.kind.label ?? 'other'} tyres ${formats.km(share.km)}',
          if (share.to != _month.lastDay)
            'before ${formats.dayMonth(share.to.addDays(1))}',
        ].join(' '),
    ].join(' · ');
    return line[0].toUpperCase() + line.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final today = ref.watch(todayProvider);
    final car = _work.car;
    final bought = YearMonth.of(car.bought);
    final tyresLine = _tyresLine(parseKm(_km.text));
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final String? monthError;
    if (_taken) {
      monthError =
          '${formats.longMonth(_month)} has km already; edit that one '
          'instead.';
    } else if (_beforeBought) {
      monthError =
          '${car.name} was bought in ${formats.longMonth(bought)}; pick '
          'that month or a later one.';
    } else {
      monthError = null;
    }

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(widget.entry == null ? 'Add km' : 'Edit km'),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: car.id,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Car',
                    helperText: car.plate,
                  ),
                  items: [
                    for (final work in widget.works)
                      DropdownMenuItem(
                        value: work.car.id,
                        child: Text(
                          work.car.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (id) {
                    if (id == null) return;
                    setState(() {
                      _carId = id;
                      if (widget.entry == null) {
                        _month = _work.nextMonth(today);
                      }
                    });
                  },
                ),
                const SizedBox(height: 16),
                MonthField(
                  month: _month,
                  first: bought,
                  last: YearMonth.of(today),
                  onChanged: (month) => setState(() => _month = month),
                  errorText: monthError,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _km,
                  autofocus: widget.entry == null,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
                  ],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  decoration: const InputDecoration(
                    labelText: 'Km driven',
                    suffixText: 'km',
                  ),
                  validator: _validate,
                ),
                if (tyresLine != null) ...[
                  const SizedBox(height: 8),
                  Text(tyresLine, style: secondary),
                ],
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _saving || _taken || _beforeBought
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
