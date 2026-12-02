import 'package:flutter_test/flutter_test.dart';
import 'package:duka_pos/utils/report_date_window.dart';

void main() {
  group('ReportDateWindow', () {
    test('converts an inclusive leap-day range to a half-open window', () {
      final window = ReportDateWindow.inclusive(
        start: DateTime(2024, 2, 28, 17),
        end: DateTime(2024, 2, 29, 9),
      );

      expect(window.since, DateTime(2024, 2, 28));
      expect(window.until, DateTime(2024, 3, 1));
      expect(window.lastIncludedDay, DateTime(2024, 2, 29));
      expect(window.calendarDays, 2);
    });

    test('builds adjacent previous windows of equal calendar length', () {
      final current = ReportDateWindow.trailingDays(
        anchor: DateTime(2025, 1, 1, 15),
        days: 7,
      );

      expect(current.since, DateTime(2024, 12, 26));
      expect(current.until, DateTime(2025, 1, 2));
      expect(current.immediatelyPrevious.since, DateTime(2024, 12, 19));
      expect(current.immediatelyPrevious.until, current.since);
    });

    test('rejects reversed ranges and empty preset windows', () {
      expect(
        () => ReportDateWindow.inclusive(
          start: DateTime(2025, 1, 2),
          end: DateTime(2025, 1, 1),
        ),
        throwsArgumentError,
      );
      expect(
        () => ReportDateWindow.trailingDays(
          anchor: DateTime(2025, 1, 1),
          days: 0,
        ),
        throwsArgumentError,
      );
    });
  });
}
