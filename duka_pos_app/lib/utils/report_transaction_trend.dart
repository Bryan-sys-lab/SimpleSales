import '../models/models.dart';
import 'report_date_window.dart';
import '../widgets/chart.dart';

List<PosLinePoint> reportTransactionTrend({
  required Iterable<Sale> sales,
  required ReportDateWindow window,
  required String Function(DateTime day) formatDay,
}) {
  final Map<DateTime, int> counts = <DateTime, int>{};
  for (final Sale sale in sales) {
    final DateTime? timestamp = DateTime.tryParse(sale.createdAt)?.toLocal();
    if (timestamp == null) continue;
    final DateTime day =
        DateTime(timestamp.year, timestamp.month, timestamp.day);
    if (day.isBefore(window.since) || !day.isBefore(window.until)) continue;
    counts.update(day, (int count) => count + 1, ifAbsent: () => 1);
  }

  return <PosLinePoint>[
    for (int offset = 0; offset < window.calendarDays; offset++)
      _pointFor(
        day: DateTime(
          window.since.year,
          window.since.month,
          window.since.day + offset,
        ),
        counts: counts,
        formatDay: formatDay,
      ),
  ];
}

PosLinePoint _pointFor({
  required DateTime day,
  required Map<DateTime, int> counts,
  required String Function(DateTime day) formatDay,
}) {
  final int count = counts[day] ?? 0;
  return PosLinePoint(
    label: formatDay(day),
    value: count,
    valueLabel: '$count',
  );
}
