import 'package:duka_pos/models/models.dart';
import 'package:duka_pos/screens/open_cost_group_detail_screen.dart';
import 'package:duka_pos/services/app_state.dart';
import 'package:duka_pos/ui/components/surface.dart';
import 'package:duka_pos/utils/money.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('cost-pool details remain readable on a compact phone',
      (WidgetTester tester) async {
    tester.useDevice(Device.compact);

    await tester.pumpApp(
      home: OpenCostGroupDetailScreen(
        poolId: 42,
        loadPools: () async => <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 42,
            'name': 'Spring inventory',
            'note': 'Seasonal stock',
            'invested_minor': 1250000,
            'recovered_minor': 250000,
          },
        ],
        loadProducts: () async => <Product>[],
        loadEntries: (int _) async => <Map<String, dynamic>>[],
      ),
      textScaler: TextScaler.linear(1.25),
    );
    await tester.pump();

    expect(find.text('Spring inventory'), findsOneWidget);
    expect(find.byType(SurfaceCard), findsNWidgets(3));
    expect(tester.getTopLeft(find.byType(SurfaceCard).first).dx, 0);
    expect(find.widgetWithText(TextButton, 'Edit'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Delete'), findsOneWidget);
    final addCostButton = find.widgetWithText(FilledButton, 'Add cost to pool');
    expect(addCostButton, findsOneWidget);
    expect(tester.widget<FilledButton>(addCostButton).onPressed, isNotNull);
    tester.expectNoOverflow('cost group detail at compact width');
  });

  testWidgets('adding pool cost does not depend on linked items',
      (WidgetTester tester) async {
    tester.useDevice(Device.compact);

    await tester.pumpApp(
      home: OpenCostGroupDetailScreen(
        poolId: 42,
        loadPools: () async => <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 42,
            'name': 'Spring inventory',
            'note': 'Seasonal stock',
            'invested_minor': 1250000,
            'recovered_minor': 250000,
          },
        ],
        loadProducts: () async => <Product>[
          Product(
            name: 'Tea',
            category: 'Drinks',
            costPrice: Money.fromMinor(1000),
            sellPrice: Money.fromMinor(1500),
            stockQty: 4,
            costPoolId: 42,
            reorderLevel: 1,
            updatedAt: '2026-11-22T00:00:00Z',
          ),
        ],
        loadEntries: (int _) async => <Map<String, dynamic>>[],
      ),
    );
    await tester.pump();

    expect(find.text('Tea'), findsOneWidget);
    final addCostButton = find.widgetWithText(FilledButton, 'Add cost to pool');
    expect(addCostButton, findsOneWidget);
    expect(tester.widget<FilledButton>(addCostButton).onPressed, isNotNull);
  });

  testWidgets('adding pool cost does not ask to restock a linked item',
      (WidgetTester tester) async {
    tester.useDevice(Device.compact);
    final state = AppState()
      ..owner = Owner(
        id: 1,
        name: 'Owner',
        pinHash: 'hash',
        shopName: 'Shop',
        createdAt: '2026-01-01T00:00:00Z',
      )
      ..isOwnerSession = true;
    await tester.pumpApp(
      appState: state,
      home: OpenCostGroupDetailScreen(
        poolId: 42,
        loadPools: () async => <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 42,
            'name': 'Spring inventory',
            'note': 'Seasonal stock',
            'invested_minor': 1250000,
            'recovered_minor': 250000,
          },
        ],
        loadProducts: () async {
          return <Product>[
            Product(
              id: 7,
              name: 'Tea',
              category: 'Drinks',
              costPrice: Money.fromMinor(1000),
              sellPrice: Money.fromMinor(1500),
              stockQty: 4,
              costPoolId: 42,
              reorderLevel: 1,
              updatedAt: '2026-11-22T00:00:00Z',
            ),
          ];
        },
        loadEntries: (int _) async => <Map<String, dynamic>>[],
      ),
    );

    final addCostButton = find.widgetWithText(FilledButton, 'Add cost to pool');
    await tester.ensureVisible(addCostButton);
    await tester.tap(addCostButton);
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(AlertDialog, 'Add cost to pool'),
      findsOneWidget,
    );
    expect(find.text('Amount'), findsOneWidget);
    expect(find.text('Stock item'), findsNothing);
    expect(find.text('Adjustment'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });
}
