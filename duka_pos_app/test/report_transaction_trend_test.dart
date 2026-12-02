import 'package:flutter_test/flutter_test.dart';
import 'package:duka_pos/models/models.dart';
import 'package:duka_pos/utils/money.dart';
import 'package:duka_pos/utils/report_date_window.dart';
import 'package:duka_pos/utils/report_transaction_trend.dart';

Sale _sale(String createdAt) => Sale(
      staffName: 'Cashier',
      total: Money.fromMinor(100),
      profit: Money.fromMinor(20),
      createdAt: createdAt,
    );

void main() {
  test('groups sales by local day and fills days without transactions', () {
    final ReportDateWindow window = ReportDateWindow.inclusive(
      start: DateTime(2026, 12, 1),
      end: DateTime(2026, 12, 3),
    );
    final points = reportTransactionTrend(
      sales: <Sale>[
        _sale(DateTime(2026, 12, 1, 9).toIso8601String()),
        _sale(DateTime(2026, 12, 1, 17).toIso8601String()),
        _sale(DateTime(2026, 12, 3, 10).toIso8601String()),
      ],
      window: window,
      formatDay: (DateTime day) => '${day.month}/${day.day}',
    );

    expect(points.map((point) => point.value), <int>[2, 0, 1]);
  });

  test('ignores malformed and out-of-window sale timestamps', () {
    final ReportDateWindow window = ReportDateWindow.inclusive(
      start: DateTime(2026, 12, 2),
      end: DateTime(2026, 12, 2),
    );
    final points = reportTransactionTrend(
      sales: <Sale>[
        _sale('not-a-timestamp'),
        _sale(DateTime(2026, 12, 1, 23).toIso8601String()),
        _sale(DateTime(2026, 12, 3).toIso8601String()),
        _sale(DateTime(2026, 12, 2, 11).toIso8601String()),
      ],
      window: window,
      formatDay: (DateTime day) => '${day.month}/${day.day}',
    );

    expect(points, hasLength(1));
    expect(points.single.value, 1);
  });
}
