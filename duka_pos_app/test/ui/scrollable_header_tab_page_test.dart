import 'package:duka_pos/ui/layout/scrollable_header_tab_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final double height in <double>[640, 400]) {
    for (final double textScale in <double>[1, 2]) {
      testWidgets(
        'keeps tabs above content at ${height.toInt()}px and '
        '${textScale}x text',
        (WidgetTester tester) async {
          tester.view.physicalSize = Size(320, height);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: MediaQuery(
                  data: MediaQueryData(
                    size: Size(320, height),
                    textScaler: TextScaler.linear(textScale),
                  ),
                  child: DefaultTabController(
                    length: 4,
                    child: ScrollableHeaderTabPage(
                      header: const Column(
                        children: <Widget>[
                          Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('Report controls and selected period'),
                          ),
                          SizedBox(height: 500),
                        ],
                      ),
                      tabBar: const TabBar(
                        isScrollable: true,
                        tabs: <Widget>[
                          Tab(
                            icon: Icon(Icons.insights_outlined),
                            text: 'Overview',
                          ),
                          Tab(
                            icon: Icon(Icons.receipt_long_outlined),
                            text: 'Sales',
                          ),
                          Tab(
                            icon: Icon(Icons.inventory_2_outlined),
                            text: 'Products',
                          ),
                          Tab(
                            icon: Icon(Icons.people_alt_outlined),
                            text: 'Team and till',
                          ),
                        ],
                      ),
                      tabBarView: TabBarView(
                        children: <Widget>[
                          ListView(
                            children: const <Widget>[
                              ListTile(title: Text('First report item')),
                              SizedBox(height: 800),
                            ],
                          ),
                          ListView(
                            children: const <Widget>[
                              ListTile(title: Text('Sales report item')),
                            ],
                          ),
                          ListView(
                            children: const <Widget>[
                              ListTile(title: Text('Product report item')),
                            ],
                          ),
                          ListView(
                            children: const <Widget>[
                              ListTile(title: Text('Second report item')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          expect(tester.takeException(), isNull);
          final Rect initialTabs = tester.getRect(find.byType(TabBar));
          expect(initialTabs.bottom, lessThan(height));
          expect(
            tester.getRect(find.text('First report item')).top,
            greaterThanOrEqualTo(initialTabs.bottom),
          );

          final double initialTabTop = initialTabs.top;
          final double initialHeaderTop = tester
              .getTopLeft(find.text('Report controls and selected period'))
              .dy;
          await tester.drag(
            find.byKey(const ValueKey<String>('scrollable-tab-header')),
            const Offset(0, -60),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          final Rect visibleTabs = tester.getRect(find.byType(TabBar));
          expect(visibleTabs.top, closeTo(initialTabTop, 1));
          expect(
            tester
                .getTopLeft(find.text('Report controls and selected period'))
                .dy,
            lessThan(initialHeaderTop),
          );
          expect(
            tester.getRect(find.byType(TabBarView)).top,
            greaterThanOrEqualTo(visibleTabs.bottom),
          );

          expect(
            tester.widget<TabBar>(find.byType(TabBar)).isScrollable,
            isTrue,
          );
          final Finder tabScrollable = find.descendant(
            of: find.byType(TabBar),
            matching: find.byWidgetPredicate(
              (Widget widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.right,
            ),
          );
          expect(tabScrollable, findsOneWidget);
          final double initialOffset =
              tester.state<ScrollableState>(tabScrollable).position.pixels;
          final double maxOffset = tester
              .state<ScrollableState>(tabScrollable)
              .position
              .maxScrollExtent;
          expect(maxOffset, greaterThan(0));
          await tester.drag(tabScrollable, const Offset(-120, 0));
          await tester.pumpAndSettle();
          final double scrolledOffset =
              tester.state<ScrollableState>(tabScrollable).position.pixels;
          expect(scrolledOffset, greaterThan(initialOffset));
        },
      );
    }
  }
}
