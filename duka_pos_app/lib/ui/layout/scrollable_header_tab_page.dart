import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A tab page that keeps navigation visible while allowing a long header to scroll.
class ScrollableHeaderTabPage extends StatelessWidget {
  const ScrollableHeaderTabPage({
    required this.header,
    required this.tabBar,
    required this.tabBarView,
    super.key,
  });

  final Widget header;
  final TabBar tabBar;
  final TabBarView tabBarView;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxHeaderHeight =
            math.min(constraints.maxHeight * 0.4, 320);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeaderHeight),
              child: Scrollbar(
                child: SingleChildScrollView(
                  key: const ValueKey<String>('scrollable-tab-header'),
                  primary: false,
                  child: header,
                ),
              ),
            ),
            Material(
              color: Theme.of(context).colorScheme.surface,
              child: tabBar,
            ),
            Expanded(child: tabBarView),
          ],
        );
      },
    );
  }
}
