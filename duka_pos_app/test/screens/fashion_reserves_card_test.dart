import 'package:duka_pos/l10n/generated/app_localizations.dart';
import 'package:duka_pos/screens/fashion_dashboard_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  testWidgets('fashion reserves panel presents its balance and statuses',
      (tester) async {
    tester.useDevice(Device.compact);
    await tester.pumpApp(
      home: const Scaffold(
        body: SingleChildScrollView(
          child: FashionReservesCard(onOpenReserves: _onOpenReserves),
        ),
      ),
    );

    final AppLocalizations l10n = AppLocalizations.of(
      tester.element(find.byType(FashionReservesCard)),
    );
    expect(find.text(l10n.dashboardLaybyBalance), findsOneWidget);
    expect(find.text(l10n.fashionDashboardReservesOpen), findsOneWidget);
    expect(
      find.text(l10n.fashionDashboardReservesAwaitingPayment),
      findsOneWidget,
    );
    expect(find.text(l10n.fashionDashboardReservesReady), findsOneWidget);
    tester.expectNoOverflow('compact fashion reserves panel');
  });

  testWidgets('fashion reserves panel wraps status labels at large text',
      (tester) async {
    tester.useDevice(Device.compact);
    await tester.pumpApp(
      textScaler: const TextScaler.linear(2),
      home: const Scaffold(
        body: SingleChildScrollView(
          child: FashionReservesCard(onOpenReserves: _onOpenReserves),
        ),
      ),
    );

    tester.expectNoOverflow('large-text fashion reserves panel');
  });
}

void _onOpenReserves() {}
