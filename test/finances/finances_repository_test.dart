import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/finances/balance.dart';
import 'package:just_utilities/src/models/finances/finance_chart.dart';
import 'package:just_utilities/src/models/finances/finances_settings.dart';
import 'package:just_utilities/src/models/shared/chart_period.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/fx_rates.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/shared/year_month.dart';
import 'package:just_utilities/src/models/stocks/stock.dart';
import 'package:just_utilities/src/repositories/finances/finances_repository.dart';
import 'package:just_utilities/src/repositories/shared/exchange_rates.dart';
import 'package:just_utilities/src/repositories/stocks/stocks_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';

import '../support/finances_seed.dart';

void main() {
  late AppDatabase db;
  late FinancesRepository repository;

  setUp(() async {
    db = await MemoryDatabases().open();
    repository = FinancesRepository(db);
  });

  tearDown(() => db.close());

  test('balances and salaries are read back by month', () async {
    for (final item in sampleBalances().reversed) {
      await repository.saveBalance(item);
    }
    for (final item in sampleSalaries().reversed) {
      await repository.saveSalary(item);
    }

    final balances = await repository.watchBalances().first;
    expect(
      [for (final b in balances) b.month.toString()],
      ['2025-11', '2025-12', '2026-01', '2026-02', '2026-03', '2026-05'],
    );
    expect(balances[3].oneOff, isTrue);
    expect(balances[3].note, 'Bought a car');
    final salaries = await repository.watchSalaries().first;
    expect(salaries.first.month, const YearMonth(2025, 11));
    expect(salaries.last.gross, 44000);
  });

  test('an edit replaces the record, a delete removes it', () async {
    final saved = await repository.saveBalance(balance('2026-01', 1000));
    final edited = Balance(
      id: saved.id,
      uuid: saved.uuid,
      month: saved.month,
      amount: 1500,
      currency: FinanceCurrency.eur,
    );
    await repository.saveBalance(edited);
    expect(await repository.watchBalances().first, [edited]);

    await repository.deleteBalance(saved.id!);
    expect(await repository.watchBalances().first, isEmpty);

    final pay = await repository.saveSalary(salary('2026-01', 30000, 40000));
    await repository.deleteSalary(pay.id!);
    expect(await repository.watchSalaries().first, isEmpty);
  });

  test('each tab has its own charts, none at first', () async {
    expect(await repository.watchCharts(FinancesTab.savings).first, isEmpty);
    final savings = [
      newFinanceChart(FinanceChartKind.savingsPerMonth),
      newFinanceChart(FinanceChartKind.balanceOverTime)
          .withPeriod(ChartPeriod.year1),
    ];
    await repository.saveCharts(FinancesTab.savings, savings);
    expect(await repository.watchCharts(FinancesTab.savings).first, savings);
    expect(await repository.watchCharts(FinancesTab.salary).first, isEmpty);
    expect(await repository.watchAllCharts().first, {
      FinancesTab.savings: savings,
    });
  });

  test('a chart of a kind this version lacks is skipped', () async {
    await db.put(const Collection<String>('financesCharts'), 'salary', {
      'charts': [
        {'uuid': 'a', 'kind': 'bonusOverTime', 'period': 'all'},
        {'uuid': 'b', 'kind': 'taxOverTime', 'period': 'month6'},
      ],
    });
    final charts = await repository.watchCharts(FinancesTab.salary).first;
    expect(charts, [
      const FinanceChart(
        FinanceChartKind.taxOverTime,
        uuid: 'b',
        period: ChartPeriod.month6,
      ),
    ]);
  });

  test('the currency of the totals is kept once picked', () async {
    expect(await repository.watchSettings().first, isNull);
    await repository.saveSettings(
      const FinancesSettings(currency: FinanceCurrency.eur),
    );
    expect(
      await repository.watchSettings().first,
      const FinancesSettings(currency: FinanceCurrency.eur),
    );
  });

  test('deleting everything leaves Stocks and the exchange rates', () async {
    await seedFinances(
      charts: {
        FinancesTab.salary: [FinanceChartKind.salaryOverTime],
      },
    )(db);
    final stocks = StocksRepository(db);
    await stocks.addStock(
      const Stock(
        symbol: 'VUAA.DE',
        name: 'Vanguard S&P 500',
        exchange: 'XETRA',
        currency: 'EUR',
      ),
    );
    final rates = ExchangeRates(db);
    await rates.save(
      FxRates(
        date: const LocalDate(2026, 11, 27),
        perEuro: const {'SEK': 11},
        fetchedAt: DateTime.utc(2026, 11, 27),
      ),
    );

    await repository.deleteAll();

    final data = await repository.data();
    expect(data.balances, isEmpty);
    expect(data.salaries, isEmpty);
    expect(data.charts, isEmpty);
    expect(data.settings, isNull);
    expect(await stocks.stocks(), hasLength(1));
    expect(await rates.latest(), isNotNull);
  });
}
