import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/shared/local_date.dart';
import '../../models/stocks/chart_spec.dart';
import '../../models/stocks/projection.dart';
import '../../models/stocks/projection_math.dart';
import '../../models/stocks/stock.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../providers/stocks/stock_actions.dart';
import '../../providers/stocks/stocks_providers.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/empty_state.dart';

/// Adds a projection (for the overall, or [initialStockId]'s stock), or
/// edits one ([projectionId]).
class ProjectionFormScreen extends ConsumerWidget {
  const ProjectionFormScreen({
    this.projectionId,
    this.initialStockId,
    super.key,
  });

  final int? projectionId;
  final int? initialStockId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stocks = ref.watch(stocksProvider).value;
    final projections = ref.watch(projectionsProvider).value;
    if (stocks == null || projections == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final projection = projectionId == null
        ? null
        : projections.where((p) => p.id == projectionId).firstOrNull;
    final stockId = projection?.stockId ?? initialStockId;
    final missing = projectionId != null && projection == null
        ? "This projection isn't here"
        : stockId != null && !stocks.any((stock) => stock.id == stockId)
        ? "This stock isn't here"
        : null;
    if (missing != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Stocks')),
        body: EmptyState(
          icon: Icons.search_off,
          title: missing,
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/stocks'),
            child: const Text('Back to Stocks'),
          ),
        ),
      );
    }
    return _ProjectionForm(
      key: ValueKey(projectionId),
      projection: projection,
      initialStockId: initialStockId,
      stocks: stocks,
    );
  }
}

class _ProjectionForm extends ConsumerStatefulWidget {
  const _ProjectionForm({
    required this.projection,
    required this.initialStockId,
    required this.stocks,
    super.key,
  });

  final Projection? projection;
  final int? initialStockId;
  final List<Stock> stocks;

  @override
  ConsumerState<_ProjectionForm> createState() => _ProjectionFormState();
}

class _ProjectionFormState extends ConsumerState<_ProjectionForm> {
  final _formKey = GlobalKey<FormState>();

  /// The projection's uuid; an edited projection keeps its own.
  late final _uuid = widget.projection?.uuid ?? newUuid();
  late final LocalDate _today;
  late final TextEditingController _name;
  late final TextEditingController _rate;
  late final TextEditingController _monthly;
  late int? _stockId;
  late LocalDate _target;
  late GrowthMethod _method;
  late final String _initial;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _today = ref.read(todayProvider);
    final formats = ref.read(formatsProvider);
    final projection = widget.projection;
    final rate = projection?.fixedRate;
    final monthly = projection?.monthly ?? 0;
    _name = TextEditingController(text: projection?.name ?? '');
    _rate = TextEditingController(
      text: rate == null ? '' : formats.input(rate * 100),
    );
    _monthly = TextEditingController(
      text: monthly > 0 ? formats.input(monthly) : '',
    );
    _stockId = projection?.stockId ?? widget.initialStockId;
    _target =
        projection?.targetDate ??
        LocalDate.fromDateTime(
          DateTime.utc(_today.year + 10, _today.month, _today.day),
        );
    _method = projection?.method ?? GrowthMethod.holdingTime;
    _initial = _snapshot;
    for (final controller in [_name, _rate, _monthly]) {
      controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _monthly.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  String get _snapshot => [
    _name.text,
    _stockId,
    _target,
    _method,
    _rate.text,
    _monthly.text,
  ].join('|');

  bool get _dirty => _snapshot != _initial;

  ChartScope get _scope => switch (_stockId) {
    final id? => ChartScope.stock(id),
    null => const ChartScope.overview(),
  };

  String get _currency =>
      widget.stocks.where((s) => s.id == _stockId).firstOrNull?.currency ??
      'EUR';

  /// The projection as the form has it now.
  Projection get _projection => Projection(
    id: widget.projection?.id,
    uuid: _uuid,
    name: _name.text.trim(),
    stockId: _stockId,
    targetDate: _target,
    method: _method,
    fixedRate: _method == GrowthMethod.fixedRate
        ? switch (parseDecimal(_rate.text)) {
            final percent? => percent / 100,
            null => null,
          }
        : null,
    monthly: parseDecimal(_monthly.text) ?? 0,
  );

  Future<void> _pickTarget() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_target.year, _target.month, _target.day),
      firstDate: DateTime(_today.year, _today.month, _today.day + 1),
      lastDate: DateTime(_today.year + 100),
    );
    if (picked != null) {
      setState(() => _target = LocalDate.fromDateTime(picked));
    }
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref.read(stockActionsProvider).saveProjection(_projection);
    if (mounted) context.pop();
  }

  Future<void> _confirmLeave() async {
    if (await confirmDiscard(context) && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final base = ref.watch(projectionBaseProvider(_scope)).value;
    final currency = _currency;
    final numbers = [FilteringTextInputFormatter.allow(RegExp(r"[0-9.,\s']"))];
    const keyboard = TextInputType.numberWithOptions(decimal: true);

    String rateNote(double? rate, String unavailable) =>
        rate == null ? unavailable : '${formats.rate(rate)} a year now';

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(
            widget.projection == null ? 'New projection' : 'Edit projection',
          ),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                TextFormField(
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (text) => text == null || text.trim().isEmpty
                      ? 'Enter a name'
                      : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int?>(
                  initialValue: _stockId,
                  decoration: const InputDecoration(labelText: 'For'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Overall')),
                    for (final stock in widget.stocks)
                      DropdownMenuItem(
                        value: stock.id,
                        child: Text(stock.ticker),
                      ),
                  ],
                  onChanged: (id) => setState(() => _stockId = id),
                ),
                const SizedBox(height: 16),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _pickTarget,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Target date',
                      prefixIcon: Icon(Icons.calendar_today_outlined),
                    ),
                    child: Text(formats.date(_target)),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Growth', style: theme.textTheme.titleSmall),
                RadioGroup<GrowthMethod>(
                  groupValue: _method,
                  onChanged: (method) {
                    if (method != null) setState(() => _method = method);
                  },
                  child: Column(
                    children: [
                      RadioListTile<GrowthMethod>(
                        value: GrowthMethod.holdingTime,
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Your return over the average holding time',
                        ),
                        subtitle: Text(
                          rateNote(
                            base?.holdingTimeRate,
                            'Needs purchases and a price',
                          ),
                        ),
                      ),
                      RadioListTile<GrowthMethod>(
                        value: GrowthMethod.totalReturn,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Your total return as a yearly rate'),
                        subtitle: Text(
                          rateNote(
                            base?.totalReturn,
                            'Needs purchases and a price',
                          ),
                        ),
                      ),
                      const RadioListTile<GrowthMethod>(
                        value: GrowthMethod.fixedRate,
                        contentPadding: EdgeInsets.zero,
                        title: Text('A fixed yearly rate'),
                      ),
                    ],
                  ),
                ),
                if (_method == GrowthMethod.fixedRate) ...[
                  TextFormField(
                    controller: _rate,
                    keyboardType: keyboard,
                    inputFormatters: numbers,
                    decoration: const InputDecoration(
                      labelText: 'Yearly rate (%)',
                      hintText: '8',
                    ),
                    validator: (text) {
                      if (text == null || text.trim().isEmpty) {
                        return 'Enter the rate';
                      }
                      return parseDecimal(text) == null
                          ? 'Enter a number, like 8 or 7.5'
                          : null;
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 8),
                TextFormField(
                  controller: _monthly,
                  keyboardType: keyboard,
                  inputFormatters: numbers,
                  decoration: InputDecoration(
                    labelText:
                        'Monthly contribution '
                        '(${formats.currencySymbol(currency)}), optional',
                    helperText:
                        'Added every month from '
                        '${formats.monthYear(_today.addDays(32 - _today.day))}',
                  ),
                  validator: (text) =>
                      text == null ||
                          text.trim().isEmpty ||
                          parseDecimal(text) != null
                      ? null
                      : 'Enter a number, like 500',
                ),
                const SizedBox(height: 16),
                _Result(
                  projection: _projection,
                  base: base,
                  currency: currency,
                  today: _today,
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

/// Where the projection gets to as the form stands, or why it can't be
/// worked out.
class _Result extends ConsumerWidget {
  const _Result({
    required this.projection,
    required this.base,
    required this.currency,
    required this.today,
  });

  final Projection projection;
  final ProjectionBase? base;
  final String currency;
  final LocalDate today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final base = this.base;
    final outcome = base == null
        ? const ProjectionOutcome.unavailable('No price yet')
        : project(projection, base, today);
    final value = outcome.value;
    final start = base?.value;
    final dates = contributionDates(today, projection.targetDate);
    final text = value == null || start == null
        ? "Can't be worked out yet: ${outcome.problem}."
        : '${formats.money(value, currency)} on '
              '${formats.date(projection.targetDate)}, from today\'s value '
              '${formats.money(start, currency)}'
              '${projection.monthly > 0 && dates.isNotEmpty ? ' and ${formats.money(projection.monthly, currency)} a month from ${formats.monthYear(dates.first)} (${dates.length} times)' : ''}.';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Text(
          text,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onTertiaryContainer,
          ),
        ),
      ),
    );
  }
}
