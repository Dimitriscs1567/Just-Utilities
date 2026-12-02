import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/cars/cars_chart.dart';
import '../../models/cars/cars_math.dart';
import '../../models/cars/tyre_set.dart';
import '../../providers/cars/cars_providers.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../widgets/car_screen/car_deletes.dart';
import '../widgets/car_screen/fittings_list.dart';
import '../widgets/car_screen/km_months_list.dart';
import '../widgets/car_screen/tyre_cards.dart';
import '../widgets/shared/cars_charts_section.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/empty_state.dart';
import '../widgets/shared/plate_chip.dart';

/// A car page's tabs.
enum CarTab {
  km('Kilometers'),
  tyres('Tyres');

  const CarTab(this.title);

  final String title;
}

enum _CarAction { edit, delete }

/// One car: its Kilometers tab (the car, its km, its km charts and its
/// months by year) and its Tyres tab (what's on, a card per kind, past
/// tyres, its tyre charts and its fittings), each with its own button.
class CarScreen extends ConsumerStatefulWidget {
  const CarScreen({
    required this.carId,
    this.initialTab = CarTab.km,
    super.key,
  });

  final int carId;

  /// The tab it opens on (Tyres under a set's or a fitting's form, so
  /// closing the form leads back to it).
  final CarTab initialTab;

  @override
  ConsumerState<CarScreen> createState() => _CarScreenState();
}

class _CarScreenState extends ConsumerState<CarScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(
    length: CarTab.values.length,
    vsync: this,
    initialIndex: widget.initialTab.index,
  )..addListener(() => setState(() {}));

  /// The car last shown, kept on screen while the page slides away after
  /// it was deleted.
  CarWork? _shown;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final figures = ref.watch(carsFiguresProvider);
    var work = figures?.workOf(widget.carId);
    if (work != null) {
      _shown = work;
    } else if (!(ModalRoute.isCurrentOf(context) ?? true)) {
      work = _shown;
    }
    if (work == null) {
      if (figures == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      return Scaffold(
        appBar: AppBar(title: const Text('Cars')),
        body: EmptyState(
          icon: Icons.search_off,
          title: "This car isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () => context.go('/cars'),
            child: const Text('Back to Cars'),
          ),
        ),
      );
    }

    final car = work.car;
    final path = '/cars/${car.id}';
    final tab = CarTab.values[_tabs.index];
    return Scaffold(
      appBar: AppBar(
        title: Text(car.name),
        actions: [
          PopupMenuButton<_CarAction>(
            tooltip: 'Car options',
            onSelected: (action) => switch (action) {
              _CarAction.edit => context.go('$path/edit'),
              _CarAction.delete => _delete(work!),
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: _CarAction.edit, child: Text('Edit car')),
              PopupMenuItem(
                value: _CarAction.delete,
                child: Text('Delete car'),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: [for (final tab in CarTab.values) Tab(text: tab.title)],
        ),
      ),
      floatingActionButton: switch (tab) {
        CarTab.km => FloatingActionButton.extended(
          onPressed: () => context.go('$path/km/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add km'),
        ),
        CarTab.tyres when work.current.isEmpty => FloatingActionButton.extended(
          onPressed: () => context.go('$path/tyres/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add tyres'),
        ),
        CarTab.tyres => FloatingActionButton.extended(
          onPressed: () => context.go('$path/fittings/new'),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Fit tyres'),
        ),
      },
      body: SafeArea(
        child: TabBarView(
          controller: _tabs,
          children: [
            _KmTab(work: work),
            _TyresTab(work: work),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(CarWork work) {
    final router = GoRouter.of(context);
    return deleteCar(context, ref, work, leave: () => router.go('/cars'));
  }
}

class _KmTab extends ConsumerWidget {
  const _KmTab({required this.work});

  final CarWork work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final today = ref.watch(todayProvider);
    final car = work.car;
    final scope = CarsScope.car(car.id!);
    final charts = ref.watch(carsChartsProvider(scope)).value;
    final summary = work.summary;
    final first = summary.first;
    final latest = summary.latest;
    final average = summary.averageIn(today.year);
    final conversion = car.conversion;
    final other = car.currency.other.code;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return CenteredListView(
      bottomPadding: 96,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    PlateChip(plate: car.plate),
                    const Spacer(),
                    Text(
                      'Bought ${formats.date(car.bought)}',
                      style: secondary,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: formats.amount(car.cost, car.currency.code),
                      ),
                      TextSpan(
                        text: ' = ${formats.amount(conversion.amount, other)}',
                        style: secondary,
                      ),
                    ],
                  ),
                  style: theme.textTheme.bodyLarge,
                ),
                Text(
                  'At the ECB rate of ${formats.date(conversion.date)}: '
                  '1 € = ${formats.input(conversion.perEuro(car.currency))} kr',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),
                Text('Driven in ${today.year}', style: secondary),
                Text(
                  formats.km(summary.kmIn(today.year)),
                  style: theme.textTheme.headlineSmall,
                ),
                // Without km the months' list says so.
                if (latest != null && first != null) ...[
                  Text(
                    [
                      '${latest.year == today.year ? formats.longMonthName(latest) : formats.longMonth(latest)} '
                          '${formats.km(summary.latestKm)}',
                      if (average != null) '${formats.km(average)} a month',
                    ].join(' · '),
                    style: secondary,
                  ),
                  Text(
                    '${formats.km(summary.total)} since '
                    '${formats.month(first)}',
                    style: secondary,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (charts != null && charts.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AddCarsChartButton(scope: scope),
          ),
        CarsChartsSection(scope: scope),
        const SizedBox(height: 16),
        KmMonthsList(work: work),
      ],
    );
  }
}

class _TyresTab extends ConsumerWidget {
  const _TyresTab({required this.work});

  final CarWork work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = CarsScope.tyres(work.car.id!);
    final charts = ref.watch(carsChartsProvider(scope)).value;
    return CenteredListView(
      bottomPadding: 96,
      children: [
        OnTheCarCard(work: work),
        const SizedBox(height: 12),
        for (final kind in TyreKind.values) ...[
          TyreKindCard(work: work, kind: kind),
          const SizedBox(height: 12),
        ],
        if (work.past.isNotEmpty) ...[
          PastTyresCard(work: work),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        if (charts != null && charts.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AddCarsChartButton(scope: scope),
          ),
        CarsChartsSection(scope: scope),
        const SizedBox(height: 16),
        FittingsList(work: work),
      ],
    );
  }
}
