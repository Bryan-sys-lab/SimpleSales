import 'package:duka_pos/widgets/chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('exposes and announces a selected negative financial reading',
      (WidgetTester tester) async {
    int? selected;
    await tester.pumpApp(
      home: Scaffold(
        body: PosLineChart(
          title: 'Net receipts',
          points: const <PosLinePoint>[
            PosLinePoint(
              label: '1 Dec',
              value: -125,
              valueLabel: '−KSh 125',
            ),
          ],
          allowNegative: true,
          onPointSelected: (int? index) => selected = index,
        ),
      ),
    );

    final Finder gesture = find.descendant(
      of: find.byType(PosLineChart),
      matching: find.byType(GestureDetector),
    );
    await tester.tap(gesture);
    await tester.pump();

    expect(selected, 0);
    final Semantics semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byType(PosLineChart),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(semantics.properties.label, contains('−KSh 125'));
    expect(tester.takeException(), isNull);
  });
}
