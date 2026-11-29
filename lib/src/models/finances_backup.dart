import 'backup_json.dart';
import 'balance.dart';
import 'chart_period.dart';
import 'finance_chart.dart';
import 'finance_currency.dart';
import 'finances_settings.dart';
import 'salary.dart';
import 'year_month.dart';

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

/// The Finances part of a backup file (`finances`). Balances, salaries and
/// charts carry their uuids; a chart's tab follows from its kind.
class FinancesBackup {
  const FinancesBackup({
    required this.balances,
    required this.salaries,
    required this.charts,
    required this.settings,
  });

  /// What [data] holds, for an export.
  factory FinancesBackup.of(FinancesData data) => FinancesBackup(
    balances: data.balances,
    salaries: data.salaries,
    charts: [for (final tab in FinancesTab.values) ...?data.charts[tab]],
    settings: data.settings,
  );

  /// Reads the part from a backup file. Throws `BackupException` when it
  /// isn't what a backup holds. A uuid that comes twice is taken once, and
  /// so is a month (one balance and one salary a month: the first).
  factory FinancesBackup.fromJson(Object? json) {
    final part = readMap(json);
    final balanceIds = <String>{};
    final balanceMonths = <YearMonth>{};
    final balances = <Balance>[];
    for (final element in readList(part, 'balances')) {
      final item = readMap(element);
      final balance = Balance(
        uuid: readString(item, 'uuid'),
        month: readMonth(item, 'month'),
        amount: readNonNegative(item, 'amount'),
        currency: _currency(item),
        oneOff: readBool(item, 'oneOff'),
        note: readText(item, 'note'),
      );
      if (balanceIds.add(balance.uuid) && balanceMonths.add(balance.month)) {
        balances.add(balance);
      }
    }
    final salaryIds = <String>{};
    final salaryMonths = <YearMonth>{};
    final salaries = <Salary>[];
    for (final element in readList(part, 'salaries')) {
      final item = readMap(element);
      final salary = Salary(
        uuid: readString(item, 'uuid'),
        month: readMonth(item, 'month'),
        net: readPositive(item, 'net'),
        gross: readPositive(item, 'gross'),
        currency: _currency(item),
      );
      if (salary.net > salary.gross) damaged();
      if (salaryIds.add(salary.uuid) && salaryMonths.add(salary.month)) {
        salaries.add(salary);
      }
    }
    final chartIds = <String>{};
    final charts = <FinanceChart>[];
    for (final element in readList(part, 'charts')) {
      final item = readMap(element);
      final chart = FinanceChart(
        readNamed(FinanceChartKind.values, item['kind']),
        uuid: readString(item, 'uuid'),
        period: readNamed(ChartPeriod.values, item['period']),
      );
      if (chartIds.add(chart.uuid)) charts.add(chart);
    }
    final settings = switch (part['settings']) {
      null => null,
      final Object settings => FinancesSettings(
        currency: _currency(readMap(settings)),
      ),
    };
    balances.sort((a, b) => a.month.compareTo(b.month));
    salaries.sort((a, b) => a.month.compareTo(b.month));
    return FinancesBackup(
      balances: balances,
      salaries: salaries,
      charts: charts,
      settings: settings,
    );
  }

  /// A file without a Finances part.
  static const empty = FinancesBackup(
    balances: [],
    salaries: [],
    charts: [],
    settings: null,
  );

  /// By month; their ids (a device's) aren't in the file.
  final List<Balance> balances;

  /// By month; their ids (a device's) aren't in the file.
  final List<Salary> salaries;

  /// The Savings tab's charts first, then the Salary tab's, each in order.
  final List<FinanceChart> charts;

  /// Null when the user hadn't picked a currency.
  final FinancesSettings? settings;

  Map<String, Object?> toJson() => {
    'balances': [
      for (final balance in balances)
        {
          'uuid': balance.uuid,
          'month': balance.month.toString(),
          'amount': balance.amount,
          'currency': balance.currency.code,
          'oneOff': balance.oneOff,
          'note': balance.note,
        },
    ],
    'salaries': [
      for (final salary in salaries)
        {
          'uuid': salary.uuid,
          'month': salary.month.toString(),
          'net': salary.net,
          'gross': salary.gross,
          'currency': salary.currency.code,
        },
    ],
    'charts': [
      for (final chart in charts)
        {
          'uuid': chart.uuid,
          'kind': chart.kind.name,
          'period': chart.period.name,
        },
    ],
    'settings': switch (settings) {
      null => null,
      final settings => {'currency': settings.currency.code},
    },
  };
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
