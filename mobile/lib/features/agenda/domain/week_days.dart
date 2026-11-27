import 'package:cafe_latte/features/notebook/data/entry.dart';

/// Days to show in the timetable starting on [monday]. Each weekend day uses its own school year.
List<DateTime> weekDays(DateTime monday, Iterable<Entry> entries, {required bool hideEmptyWeekends}) {
  final List<DateTime> days = List.generate(7, (i) => DateTime(monday.year, monday.month, monday.day + i));
  return hideEmptyWeekends ? days.where((day) => day.weekday <= DateTime.friday || _occupiedWeekendDay(day, entries)).toList() : days;
}

/// Whether a dated entry overlaps this weekday between September and the following September.
bool _occupiedWeekendDay(DateTime day, Iterable<Entry> entries) {
  final int year = day.year - (day.month < 9 ? 1 : 0);
  final DateTime from = DateTime(year, 9);
  final DateTime until = DateTime(year + 1, 9);
  return entries.any((entry) {
    final DateTime? start = entry.start;
    if (entry.deleted || !timedKinds.contains(entry.kind) || start == null) {
      return false;
    }
    final DateTime? end = DateTime.tryParse(entry.data['end'] as String? ?? '');
    // A deadline occupies its own day; a period ending at midnight excludes the following day.
    final DateTime finish = end != null && end.isAfter(start) ? end : start.add(const Duration(microseconds: 1));
    final DateTime first = start.isAfter(from) ? start : from;
    final DateTime last = finish.isBefore(until) ? finish : until;
    if (!first.isBefore(last)) {
      return false;
    }
    final int offset = (day.weekday - first.weekday) % 7;
    return DateTime(first.year, first.month, first.day + offset).isBefore(last);
  });
}
