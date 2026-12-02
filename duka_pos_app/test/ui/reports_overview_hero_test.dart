import 'package:duka_pos/services/analytics.dart';
import 'package:duka_pos/widgets/reports_overview_hero.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

DailyTotals _totals({
  required int total,
  int profit = 42000,
  int expenses = 10000,
  int refunds = 5000,
}) =>
    DailyTotals(
      totalMinor: total,
      grossTotalMinor: total + refunds,
      refundsMinor: refunds,
      profitMinor: profit,
      transactions: 12,
      averageMinor: 10000,
      expensesMinor: expenses,
      vatMinor: 0,
      taxableMinor: total,
    );

Widget _hero({
  required DailyTotals totals,
  required DailyTotals? previous,
}) =>
    SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: ReportsOverviewHero(
        totals: totals,
        previousTotals: previous,
        currentPeriod: 'Period: 1–30 June',
        previousStart: '2 May',
        previousEnd: '31 May',
      ),
    );

void main() {
  setUpAll(loadAppFonts);

  testWidgets('shows net-receipts basis and previous-period comparison',
      (WidgetTester tester) async {
    tester.useDevice(Device.small);
    await tester.pumpApp(
      home: _hero(
        totals: _totals(total: 120000),
        previous: _totals(total: 100000),
      ),
    );

    expect(find.text('Net receipts'), findsOneWidget);
    expect(find.textContaining('Gross sales less refunds'), findsOneWidget);
    expect(find.textContaining('+20.0% vs previous period'), findsOneWidget);
    expect(find.textContaining('Previous period'), findsOneWidget);
    expect(find.text('Gross profit'), findsOneWidget);
    expect(find.text('Net profit'), findsOneWidget);
    expect(find.text('Refunds'), findsOneWidget);
  });

  testWidgets('keeps hero readable on a compact phone at large text',
      (WidgetTester tester) async {
    tester.useDevice(Device.compact);
    await tester.pumpApp(
      home: _hero(
        totals: _totals(total: -25000, profit: -12000, refunds: 30000),
        previous: _totals(total: 0),
      ),
      textScaler: const TextScaler.linear(2),
    );

    expect(find.text('Net receipts'), findsOneWidget);
    expect(find.text('Net margin'), findsOneWidget);
    expect(find.textContaining('NaN'), findsNothing);
    expect(find.textContaining('Infinity'), findsNothing);
    tester.expectNoOverflow('reports overview hero at compact 200% text');
  });
}
