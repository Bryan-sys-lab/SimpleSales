import 'package:duka_pos/services/analytics.dart';
import 'package:duka_pos/utils/report_overview_trend.dart';
import 'package:flutter_test/flutter_test.dart';

DateBucket _bucket(
  DateTime day, {
  int sales = 0,
  int profit = 0,
  int transactions = 0,
}) {
  final String key = '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
  return DateBucket(
    day: key,
    label: '${day.month}/${day.day}',
    salesMinor: sales,
    profitMinor: profit,
    transactions: transactions,
  );
}

void main() {
  test('keeps daily buckets and negative receipts intact for short ranges', () {
    final List<DateBucket> daily = <DateBucket>[
      _bucket(DateTime(2026, 12, 1), sales: 1200, profit: 300, transactions: 2),
      _bucket(DateTime(2026, 12, 2), sales: -1500, profit: -400),
    ];

    final List<ReportTrendBucket> buckets = reportOverviewBuckets(
      daily,
      formatRange: (DateTime start, DateTime end) =>
          '${start.month}/${start.day}-${end.month}/${end.day}',
    );

    expect(buckets, hasLength(2));
    expect(buckets[1].netReceiptsMinor, -1500);
    expect(buckets[1].grossProfitMinor, -400);
    expect(buckets[1].transactions, 0);
    expect(buckets[1].endExclusive, DateTime(2026, 12, 3));

    final points = reportOverviewPoints(
      buckets: buckets,
      metric: ReportTrendMetric.netReceipts,
      formatMoneyValue: (int minor) => '$minor cents',
    );
    expect(points.map((point) => point.value), <int>[1200, -1500]);
    expect(points.last.displayValue, '-1500 cents');
  });

  test('groups long ranges into complete seven-day buckets', () {
    final DateTime firstDay = DateTime(2026, 1, 1);
    final List<DateBucket> daily = <DateBucket>[
      for (int day = 0; day < 50; day++)
        _bucket(
          DateTime(firstDay.year, firstDay.month, firstDay.day + day),
          sales: day,
          profit: day * 2,
          transactions: day % 3,
        ),
    ];

    final List<ReportTrendBucket> buckets = reportOverviewBuckets(
      daily,
      formatRange: (DateTime start, DateTime end) =>
          '${start.month}/${start.day}-${end.month}/${end.day}',
    );

    expect(buckets, hasLength(8));
    expect(buckets.first.start, firstDay);
    expect(buckets.first.endExclusive, DateTime(2026, 1, 8));
    expect(
      buckets.first.containsTimestamp(DateTime(2026, 1, 7, 23, 59)),
      isTrue,
    );
    expect(buckets.first.containsTimestamp(DateTime(2026, 1, 8)), isFalse);
    expect(buckets.first.netReceiptsMinor, 0 + 1 + 2 + 3 + 4 + 5 + 6);
    expect(
      buckets.fold<int>(0,
          (int sum, ReportTrendBucket bucket) => sum + bucket.netReceiptsMinor),
      daily.fold<int>(
          0, (int sum, DateBucket bucket) => sum + bucket.salesMinor),
    );
    expect(
      buckets.fold<int>(
          0, (int sum, ReportTrendBucket bucket) => sum + bucket.transactions),
      daily.fold<int>(
        0,
        (int sum, DateBucket bucket) => sum + bucket.transactions,
      ),
    );
    expect(buckets.last.endExclusive, DateTime(2026, 2, 20));
  });
}
