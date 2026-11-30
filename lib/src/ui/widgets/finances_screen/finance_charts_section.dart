import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/finances/finance_chart.dart';
import '../../../models/finances/finances_math.dart';
import '../../../providers/finances/finance_actions.dart';
import '../../../providers/finances/finances_providers.dart';
import '../shared/charts_editor.dart';
import '../shared/date_line_chart.dart';
import 'salary_charts.dart';
import 'savings_charts.dart';

/// The kinds of chart [tab] can still add: its own, and not on it yet (one
/// of each kind).
List<ChartChoice<FinanceChartKind>> _choices(
  FinancesTab tab,
  List<FinanceChart> charts,
) => [
  for (final kind in FinanceChartKind.values)
    if (kind.tab == tab && !charts.any((chart) => chart.kind == kind))
      ChartChoice(kind: kind, title: kind.title, description: kind.description),
];

/// A Finances tab's charts in the shared [ChartsEditor]; until it has one,
/// "Add chart" stands where they go.
class FinanceChartsSection extends ConsumerWidget {
  const FinanceChartsSection({
    required this.tab,
    required this.figures,
    super.key,
  });

  final FinancesTab tab;
  final FinancesFigures figures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final charts = ref.watch(financeChartsProvider(tab)).value;
    if (charts == null) return const SizedBox.shrink();
    void save(List<FinanceChart> charts) =>
        ref.read(financeActionsProvider).saveCharts(tab, charts);
    if (charts.isEmpty) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          onPressed: () async {
            final kind = await pickChart(context, _choices(tab, charts));
            if (kind != null) save([newFinanceChart(kind)]);
          },
          icon: const Icon(Icons.add),
          label: const Text('Add chart'),
        ),
      );
    }
    return ChartsEditor<FinanceChart, FinanceChartKind>(
      charts: charts,
      describe: (chart) => EditableChart(
        id: chart.uuid,
        title: chart.kind.title,
        period: chart.kind.hasPeriod ? chart.period : null,
        body: _body(chart),
      ),
      choices: _choices(tab, charts),
      create: newFinanceChart,
      withPeriod: (chart, period) => chart.withPeriod(period),
      onSave: save,
    );
  }

  Widget _body(FinanceChart chart) {
    const waiting = ChartMessage(
      "Waiting for today's ECB rate to convert the other currency.",
    );
    final savings = figures.savings;
    final pay = figures.pay;
    final currency = figures.currency.code;
    final period = chart.period;
    return switch (chart.kind) {
      FinanceChartKind.balanceOverTime => switch (savings) {
        null => waiting,
        final months => BalanceOverTimeChart(
          months: months,
          currency: currency,
          period: period,
        ),
      },
      FinanceChartKind.savingsPerMonth => switch (savings) {
        null => waiting,
        final months => SavingsPerMonthChart(
          months: months,
          netPay: figures.netPay,
          currency: currency,
          period: period,
        ),
      },
      FinanceChartKind.savingsPerYear => switch (savings) {
        null => waiting,
        final months => SavingsPerYearChart(
          months: months,
          netPay: figures.netPay,
          currency: currency,
        ),
      },
      FinanceChartKind.shareOfNetPay => switch ((savings, pay)) {
        (final months?, _?) => ShareOfNetPayChart(
          months: months,
          netPay: figures.netPay,
          period: period,
        ),
        _ => waiting,
      },
      FinanceChartKind.salaryOverTime => switch (pay) {
        null => waiting,
        final months => SalaryOverTimeChart(
          months: months,
          currency: currency,
          period: period,
        ),
      },
      FinanceChartKind.taxOverTime => switch (pay) {
        null => waiting,
        final months => TaxOverTimeChart(months: months, period: period),
      },
      FinanceChartKind.salaryPerYear => switch (pay) {
        null => waiting,
        final months => SalaryPerYearChart(months: months, currency: currency),
      },
    };
  }
}
