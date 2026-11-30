import '../../models/finances/balance.dart';
import '../../models/finances/finance_chart.dart';
import '../../models/finances/finances_backup.dart';
import '../../models/finances/finances_settings.dart';
import '../../models/finances/salary.dart';
import '../../services/database/app_database.dart';

/// The user's Finances data: month-end balances, salaries, each tab's charts
/// and the currency of the totals. Every record is read and written through
/// its model's `fromJson` / `toJson`.
class FinancesRepository {
  FinancesRepository(this._db);

  final AppDatabase _db;

  static const _balances = Collection<int>('balances');
  static const _salaries = Collection<int>('salaries');
  static const _charts = Collection<String>('financesCharts');
  static const _settings = Collection<String>('financesSettings');
  static const _settingsKey = 'settings';

  /// `yyyy-MM` sorts in time order.
  static const _byMonth = DataQuery(sortBy: ['month', DataQuery.key]);

  /// Every balance, by month.
  Stream<List<Balance>> watchBalances() => _db
      .watch(_balances, _byMonth)
      .map(
        (records) => [
          for (final r in records) Balance.fromJson(r.key, r.value),
        ],
      );

  /// Saves a new balance (returned with its id) or an edited one.
  Future<Balance> saveBalance(Balance balance) async {
    final id = balance.id;
    if (id != null) {
      await _db.put(_balances, id, balance.toJson());
      return balance;
    }
    return balance.copyWith(id: await _db.add(_balances, balance.toJson()));
  }

  Future<void> deleteBalance(int id) => _db.delete(_balances, id);

  /// Every salary, by month.
  Stream<List<Salary>> watchSalaries() => _db
      .watch(_salaries, _byMonth)
      .map(
        (records) => [for (final r in records) Salary.fromJson(r.key, r.value)],
      );

  /// Saves a new salary (returned with its id) or an edited one.
  Future<Salary> saveSalary(Salary salary) async {
    final id = salary.id;
    if (id != null) {
      await _db.put(_salaries, id, salary.toJson());
      return salary;
    }
    return salary.copyWith(id: await _db.add(_salaries, salary.toJson()));
  }

  Future<void> deleteSalary(int id) => _db.delete(_salaries, id);

  /// The charts on [tab], in order; none until the user adds some.
  Stream<List<FinanceChart>> watchCharts(FinancesTab tab) => _db
      .watchRecord(_charts, tab.key)
      .map((json) => json == null ? const [] : FinanceChart.listFromJson(json));

  /// Every tab's charts.
  Stream<Map<FinancesTab, List<FinanceChart>>> watchAllCharts() =>
      _db.watch(_charts).map(_chartsByTab);

  Future<void> saveCharts(FinancesTab tab, List<FinanceChart> charts) =>
      _db.put(_charts, tab.key, FinanceChart.listToJson(charts));

  static Map<FinancesTab, List<FinanceChart>> _chartsByTab(
    List<DataRecord<String>> records,
  ) => {
    for (final r in records)
      ?FinancesTab.values.asNameMap()[r.key]: FinanceChart.listFromJson(
        r.value,
      ),
  };

  /// The currency the user picked for the totals; null until they pick one.
  Stream<FinancesSettings?> watchSettings() => _db
      .watchRecord(_settings, _settingsKey)
      .map((json) => json == null ? null : FinancesSettings.fromJson(json));

  Future<void> saveSettings(FinancesSettings settings) =>
      _db.put(_settings, _settingsKey, settings.toJson());

  /// Everything at one moment: what a backup holds.
  Future<FinancesData> data() => _db.transaction((session) async {
    final (balances, salaries, charts, settings) = await (
      session.find(_balances, _byMonth),
      session.find(_salaries, _byMonth),
      session.find(_charts),
      session.get(_settings, _settingsKey),
    ).wait;
    return FinancesData(
      balances: [for (final r in balances) Balance.fromJson(r.key, r.value)],
      salaries: [for (final r in salaries) Salary.fromJson(r.key, r.value)],
      charts: _chartsByTab(charts),
      settings: settings == null ? null : FinancesSettings.fromJson(settings),
    );
  });

  /// Adds what [plan] adds, in one transaction, and says what it added.
  /// Anything that has appeared here since the plan was made is skipped (a
  /// uuid, a month that has a balance or salary, a kind of chart on its
  /// tab), so importing twice adds nothing the second time.
  Future<ImportedFinances> importBackup(
    FinancesImport plan,
  ) => _db.transaction((session) async {
    final balancesHere = [
      for (final r in await session.find(_balances))
        Balance.fromJson(r.key, r.value),
    ];
    final balanceIds = {for (final b in balancesHere) b.uuid};
    final balanceMonths = {for (final b in balancesHere) b.month};
    var balances = 0;
    for (final balance in plan.newBalances) {
      if (!balanceIds.add(balance.uuid) || !balanceMonths.add(balance.month)) {
        continue;
      }
      await session.add(_balances, balance.toJson());
      balances++;
    }

    final salariesHere = [
      for (final r in await session.find(_salaries))
        Salary.fromJson(r.key, r.value),
    ];
    final salaryIds = {for (final s in salariesHere) s.uuid};
    final salaryMonths = {for (final s in salariesHere) s.month};
    var salaries = 0;
    for (final salary in plan.newSalaries) {
      if (!salaryIds.add(salary.uuid) || !salaryMonths.add(salary.month)) {
        continue;
      }
      await session.add(_salaries, salary.toJson());
      salaries++;
    }

    final lists = _chartsByTab(await session.find(_charts));
    final chartIds = {
      for (final list in lists.values)
        for (final chart in list) chart.uuid,
    };
    final changed = <FinancesTab>{};
    var charts = 0;
    for (final chart in plan.newCharts) {
      final tab = chart.kind.tab;
      final list = lists.putIfAbsent(tab, () => []);
      if (list.any((here) => here.kind == chart.kind) ||
          !chartIds.add(chart.uuid)) {
        continue;
      }
      list.add(chart);
      changed.add(tab);
      charts++;
    }
    for (final tab in changed) {
      await session.put(_charts, tab.key, FinanceChart.listToJson(lists[tab]!));
    }

    final settings = plan.settings;
    if (settings != null &&
        await session.get(_settings, _settingsKey) == null) {
      await session.put(_settings, _settingsKey, settings.toJson());
    }
    return (balances: balances, salaries: salaries, charts: charts);
  });

  /// Deletes everything Finances keeps: balances, salaries, charts and the
  /// currency picked.
  Future<void> deleteAll() => _db.transaction((session) async {
    await session.deleteWhere(_balances);
    await session.deleteWhere(_salaries);
    await session.deleteWhere(_charts);
    await session.deleteWhere(_settings);
  });
}
