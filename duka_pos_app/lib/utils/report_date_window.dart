class ReportDateWindow {
  ReportDateWindow({
    required DateTime since,
    required DateTime until,
  })  : since = _day(since),
        until = _day(until) {
    if (!this.until.isAfter(this.since)) {
      throw ArgumentError.value(until, 'until', 'Must be after since');
    }
  }

  factory ReportDateWindow.inclusive({
    required DateTime start,
    required DateTime end,
  }) {
    final DateTime since = _day(start);
    final DateTime last = _day(end);
    if (last.isBefore(since)) {
      throw ArgumentError.value(end, 'end', 'Must not precede start');
    }
    return ReportDateWindow(
      since: since,
      until: DateTime(last.year, last.month, last.day + 1),
    );
  }

  factory ReportDateWindow.trailingDays({
    required DateTime anchor,
    required int days,
  }) {
    if (days < 1) throw ArgumentError.value(days, 'days');
    final DateTime last = _day(anchor);
    return ReportDateWindow.inclusive(
      start: DateTime(last.year, last.month, last.day - days + 1),
      end: last,
    );
  }

  final DateTime since;
  final DateTime until;

  DateTime get lastIncludedDay =>
      DateTime(until.year, until.month, until.day - 1);

  int get calendarDays => DateTime.utc(until.year, until.month, until.day)
      .difference(DateTime.utc(since.year, since.month, since.day))
      .inDays;

  ReportDateWindow get immediatelyPrevious => ReportDateWindow(
        since: DateTime(since.year, since.month, since.day - calendarDays),
        until: since,
      );

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
