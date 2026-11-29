import 'package:duka_pos/l10n/generated/app_localizations.dart';
import 'package:duka_pos/services/analytics.dart';
import 'package:duka_pos/screens/analytics_shared.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  testWidgets('analytics KPIs balance two-column rows on compact screens',
      (tester) async {
    tester.useDevice(Device.compact);
    await tester.pumpApp(
      home: const Scaffold(
        body: SingleChildScrollView(
          child: KpiGrid(
            totals: DailyTotals.empty,
            previous: DailyTotals.empty,
            days: 7,
          ),
        ),
      ),
    );

    final Finder cards = find.byType(KpiCard);
    expect(cards, findsNWidgets(6));
    expect(
      tester.getTopLeft(cards.at(0)).dy,
      tester.getTopLeft(cards.at(1)).dy,
    );
    expect(
      tester.getTopLeft(cards.at(2)).dy,
      greaterThan(tester.getTopLeft(cards.at(0)).dy),
    );
    expect(
      tester.getSize(cards.at(2)).height,
      tester.getSize(cards.at(3)).height,
    );
    tester.expectNoOverflow('compact analytics KPI grid');
  });

  testWidgets('analytics KPIs use three equal columns on wider screens',
      (tester) async {
    tester.useDevice(Device.tablet);
    await tester.pumpApp(
      home: const Scaffold(
        body: SingleChildScrollView(
          child: KpiGrid(
            totals: DailyTotals.empty,
            previous: DailyTotals.empty,
            days: 7,
          ),
        ),
      ),
    );

    final Finder cards = find.byType(KpiCard);
    expect(cards, findsNWidgets(6));
    final AppLocalizations l10n = AppLocalizations.of(
      tester.element(find.byType(KpiGrid)),
    );
    final List<String> expectedOrder = <String>[
      l10n.analyticsProfitLabel,
      l10n.analyticsCogsLabel,
      l10n.analyticsNetProfitLabel,
      l10n.analyticsMarginLabel,
      l10n.analyticsTransactionsLabel,
      l10n.analyticsAvgBasketLabel,
    ];
    for (int index = 0; index < expectedOrder.length; index++) {
      expect(
        find.descendant(
          of: cards.at(index),
          matching: find.text(expectedOrder[index]),
        ),
        findsOneWidget,
      );
    }
    final double firstRow = tester.getTopLeft(cards.at(0)).dy;
    for (int index = 0; index < 3; index++) {
      expect(tester.getTopLeft(cards.at(index)).dy, firstRow);
      expect(
        tester.getSize(cards.at(index)).height,
        tester.getSize(cards.at(0)).height,
      );
    }
    expect(tester.getTopLeft(cards.at(3)).dy, greaterThan(firstRow));
    tester.expectNoOverflow('tablet analytics KPI grid');
  });

  testWidgets('KPI labels and captions wrap under large text scaling',
      (tester) async {
    tester.useDevice(Device.compact);
    await tester.pumpApp(
      textScaler: const TextScaler.linear(2),
      home: const Scaffold(
        body: SingleChildScrollView(
          child: KpiGrid(
            totals: DailyTotals.empty,
            previous: DailyTotals.empty,
            days: 7,
          ),
        ),
      ),
    );

    tester.expectNoOverflow('large-text analytics KPI grid');
  });
}
