import 'package:flutter/foundation.dart';

import '../services/analytics.dart';
import '../widgets/chart.dart';

enum ReportTrendMetric {
  netReceipts,
  grossProfit,
  transactions,
}

@immutable
class ReportTrendBucket {
  const ReportTrendBucket({
    required this.start,
    required this.endExclusive,
    required this.label,
    required this.netReceiptsMinor,
    required this.grossProfitMinor,
    required this.transactions,
  });

  final DateTime start;
  final DateTime endExclusive;
  final String label;
  final int netReceiptsMinor;
  final int grossProfitMinor;
  final int transactions;

  bool containsTimestamp(DateTime timestamp) {
    final DateTime local = timestamp.toLocal();
    return !local.isBefore(start) && local.isBefore(endExclusive);
  }

  int valueFor(ReportTrendMetric metric) => switch (metric) {
        ReportTrendMetric.netReceipts => netReceiptsMinor,
        ReportTrendMetric.grossProfit => grossProfitMinor,
        ReportTrendMetric.transactions => transactions,
      };
}

List<ReportTrendBucket> reportOverviewBuckets(
  List<DateBucket> daily, {
  required String Function(DateTime start, DateTime end) formatRange,
}) {
  final int groupSize = daily.length > 45 ? 7 : 1;
  final List<ReportTrendBucket> buckets = <ReportTrendBucket>[];

  for (int startIndex = 0; startIndex < daily.length; startIndex += groupSize) {
    final int endIndex = startIndex + groupSize < daily.length
        ? startIndex + groupSize
        : daily.length;
    final List<DateBucket> slice = daily.sublist(startIndex, endIndex);
    final DateTime start = slice.first.date;
    final DateTime end = slice.last.date;
    buckets.add(
      ReportTrendBucket(
        start: start,
        endExclusive: DateTime(end.year, end.month, end.day + 1),
        label: formatRange(start, end),
        netReceiptsMinor: slice.fold<int>(
          0,
          (int sum, DateBucket bucket) => sum + bucket.salesMinor,
        ),
        grossProfitMinor: slice.fold<int>(
          0,
          (int sum, DateBucket bucket) => sum + bucket.profitMinor,
        ),
        transactions: slice.fold<int>(
          0,
          (int sum, DateBucket bucket) => sum + bucket.transactions,
        ),
      ),
    );
  }
  return buckets;
}

List<PosLinePoint> reportOverviewPoints({
  required List<ReportTrendBucket> buckets,
  required ReportTrendMetric metric,
  required String Function(int minor) formatMoneyValue,
}) =>
    <PosLinePoint>[
      for (final ReportTrendBucket bucket in buckets)
        PosLinePoint(
          label: bucket.label,
          value: bucket.valueFor(metric),
          valueLabel: metric == ReportTrendMetric.transactions
              ? '${bucket.transactions}'
              : formatMoneyValue(bucket.valueFor(metric)),
        ),
    ];
