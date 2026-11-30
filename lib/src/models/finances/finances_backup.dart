import '../shared/backup_file.dart';
import '../shared/backup_json.dart';
import '../shared/chart_period.dart';
import '../shared/finance_currency.dart';
import '../shared/year_month.dart';
import 'balance.dart';
import 'finance_chart.dart';
import 'finances_settings.dart';
import 'salary.dart';

/// Everything Finances keeps for the user at one moment: what a backup
/// holds.
class FinancesData {
  const FinancesData({
    required this.balances,
    required this.salaries,
    required this.charts,
    required this.settings,
  });

  /// By month.
  final List<Balance> balances;

  /// By month.
  final List<Salary> salaries;

  /// Each tab's charts, in order.
  final Map<FinancesTab, List<FinanceChart>> charts;

  /// Null until the user picks a currency on the chip.
  final FinancesSettings? settings;
}

/// What a backup's Finances stores hold: balances, salaries and charts with
/// their uuids, and the currency of the totals.
class FinancesBackup {
  const FinancesBackup({
    required this.balances,
    required this.salaries,
    required this.charts,
    required this.settings,
  });

  /// Reads the Finances stores of a backup ([stores], in the current
  /// version): the database's records. Throws `BackupException` when they
  /// aren't what the database keeps. A uuid that comes twice is taken once,
  /// and so is a month (one balance and one salary a month: the first).
  factory FinancesBackup.fromStores(Map<String, List<BackupRecord>> stores) {
    final balanceIds = <String>{};
    final balanceMonths = <YearMonth>{};
    final balances = <Balance>[];
    for (final record in stores[balancesStore] ?? const <BackupRecord>[]) {
      intKeyOf(record);
      final value = record.value;
      final balance = Balance(
        uuid: readString(value, 'uuid'),
        month: readMonth(value, 'month'),
        amount: readNonNegative(value, 'amount'),
        currency: _currency(value),
        otherSavings: readNonNegative(value, 'otherSavings'),
        oneOff: readBool(value, 'oneOff'),
        note: readText(value, 'note'),
      );
      if (balanceIds.add(balance.uuid) && balanceMonths.add(balance.month)) {
        balances.add(balance);
      }
    }
    final salaryIds = <String>{};
    final salaryMonths = <YearMonth>{};
    final salaries = <Salary>[];
    for (final record in stores[salariesStore] ?? const <BackupRecord>[]) {
      intKeyOf(record);
      final value = record.value;
      final salary = Salary(
        uuid: readString(value, 'uuid'),
        month: readMonth(value, 'month'),
        net: readPositive(value, 'net'),
        gross: readPositive(value, 'gross'),
        currency: _currency(value),
      );
      if (salary.net > salary.gross) damaged();
      if (salaryIds.add(salary.uuid) && salaryMonths.add(salary.month)) {
        salaries.add(salary);
      }
    }
    // A tab's record is keyed by the tab (`savings`, `salary`), and holds
    // only that tab's kinds.
    final tabs = <FinancesTab, Map<String, Object?>>{};
    for (final record in stores[chartsStore] ?? const <BackupRecord>[]) {
      final tab = FinancesTab.values.asNameMap()[record.key] ?? damaged();
      tabs[tab] = record.value;
    }
    final chartIds = <String>{};
    final charts = <FinanceChart>[];
    for (final tab in FinancesTab.values) {
      final record = tabs[tab];
      if (record == null) continue;
      for (final element in readList(record, 'charts')) {
        final item = readMap(element);
        final chart = FinanceChart(
          readNamed(FinanceChartKind.values, item['kind']),
          uuid: readString(item, 'uuid'),
          period: readNamed(ChartPeriod.values, item['period']),
        );
        if (chart.kind.tab != tab) damaged();
        if (chartIds.add(chart.uuid)) charts.add(chart);
      }
    }
    FinancesSettings? settings;
    for (final record in stores[settingsStore] ?? const <BackupRecord>[]) {
      if (record.key != settingsKey) damaged();
      settings = FinancesSettings(currency: _currency(record.value));
    }
    balances.sort((a, b) => a.month.compareTo(b.month));
    salaries.sort((a, b) => a.month.compareTo(b.month));
    return FinancesBackup(
      balances: balances,
      salaries: salaries,
      charts: charts,
      settings: settings,
    );
  }

  /// The database's stores that hold Finances' data for the user, which a
  /// backup carries.
  static const balancesStore = 'balances';
  static const salariesStore = 'salaries';
  static const chartsStore = 'financesCharts';
  static const settingsStore = 'financesSettings';

  /// The key of the settings' one record.
  static const settingsKey = 'settings';

  /// [data]'s records in the Finances stores, keyed and saved exactly as the
  /// database keeps them, for an export.
  static Map<String, List<BackupRecord>> storesOf(FinancesData data) => {
    balancesStore: [
      for (final balance in data.balances)
        BackupRecord(balance.id!, balance.toJson()),
    ],
    salariesStore: [
      for (final salary in data.salaries)
        BackupRecord(salary.id!, salary.toJson()),
    ],
    chartsStore: [
      for (final tab in FinancesTab.values)
        if (data.charts[tab] case final charts?)
          BackupRecord(tab.key, FinanceChart.listToJson(charts)),
    ],
    settingsStore: [
      if (data.settings case final settings?)
        BackupRecord(settingsKey, settings.toJson()),
    ],
  };

  /// By month; their ids (a device's) aren't kept.
  final List<Balance> balances;

  /// By month; their ids (a device's) aren't kept.
  final List<Salary> salaries;

  /// The Savings tab's charts first, then the Salary tab's, each in order.
  final List<FinanceChart> charts;

  /// Null when the user hadn't picked a currency.
  final FinancesSettings? settings;
}

FinanceCurrency _currency(Map<String, Object?> json) =>
    FinanceCurrency.fromCode(json['currency']) ?? damaged();

/// What importing a backup would add to this device and what it leaves.
/// Balances, salaries and charts are matched by uuid, and anything this
/// device doesn't have is added; nothing here is removed or changed. A
/// balance or salary is left out when this device has another one for its
/// month (one a month), and a chart when its tab already shows that kind.
/// The backup's currency is taken only when this device hasn't picked one.
class FinancesImport {
  const FinancesImport({
    required this.newBalances,
    required this.balancesHere,
    required this.balancesLeftOut,
    required this.newSalaries,
    required this.salariesHere,
    required this.salariesLeftOut,
    required this.newCharts,
    required this.chartsHere,
    required this.chartsLeftOut,
    required this.settings,
  });

  /// Works out what importing [backup] into [here] would do.
  factory FinancesImport.plan(FinancesBackup backup, FinancesData here) {
    final balanceIds = {for (final balance in here.balances) balance.uuid};
    final balanceMonths = {for (final balance in here.balances) balance.month};
    final newBalances = <Balance>[];
    final balancesLeftOut = <Balance>[];
    for (final balance in backup.balances) {
      if (balanceIds.contains(balance.uuid)) continue;
      (balanceMonths.add(balance.month) ? newBalances : balancesLeftOut).add(
        balance,
      );
    }
    final salaryIds = {for (final salary in here.salaries) salary.uuid};
    final salaryMonths = {for (final salary in here.salaries) salary.month};
    final newSalaries = <Salary>[];
    final salariesLeftOut = <Salary>[];
    for (final salary in backup.salaries) {
      if (salaryIds.contains(salary.uuid)) continue;
      (salaryMonths.add(salary.month) ? newSalaries : salariesLeftOut).add(
        salary,
      );
    }
    final chartIds = <String>{};
    final kinds = <FinanceChartKind>{};
    for (final charts in here.charts.values) {
      for (final chart in charts) {
        chartIds.add(chart.uuid);
        kinds.add(chart.kind);
      }
    }
    final newCharts = <FinanceChart>[];
    final chartsLeftOut = <FinanceChart>[];
    var chartsHere = 0;
    for (final chart in backup.charts) {
      if (chartIds.contains(chart.uuid)) {
        chartsHere++;
      } else {
        (kinds.add(chart.kind) ? newCharts : chartsLeftOut).add(chart);
      }
    }
    return FinancesImport(
      newBalances: newBalances,
      balancesHere:
          backup.balances.length - newBalances.length - balancesLeftOut.length,
      balancesLeftOut: balancesLeftOut,
      newSalaries: newSalaries,
      salariesHere:
          backup.salaries.length - newSalaries.length - salariesLeftOut.length,
      salariesLeftOut: salariesLeftOut,
      newCharts: newCharts,
      chartsHere: chartsHere,
      chartsLeftOut: chartsLeftOut,
      settings: here.settings == null ? backup.settings : null,
    );
  }

  /// Balances this device doesn't have, for months it has none for.
  final List<Balance> newBalances;

  /// The backup's balances this device has already (by uuid).
  final int balancesHere;

  /// Balances for months this device has another balance for.
  final List<Balance> balancesLeftOut;
  final List<Salary> newSalaries;
  final int salariesHere;
  final List<Salary> salariesLeftOut;

  /// Charts to add at the end of their tabs.
  final List<FinanceChart> newCharts;
  final int chartsHere;

  /// Charts whose tab already shows their kind.
  final List<FinanceChart> chartsLeftOut;

  /// The currency to take, when this device hasn't picked one.
  final FinancesSettings? settings;

  /// Whether there's nothing to add (a currency alone isn't imported).
  bool get isEmpty =>
      newBalances.isEmpty && newSalaries.isEmpty && newCharts.isEmpty;
}

/// What an import added.
typedef ImportedFinances = ({int balances, int salaries, int charts});
