import 'package:cafe_latte/features/notebook/data/entry.dart';

/// The current and following courses, ignoring cancelled and hidden periods.
({Entry? current, Entry? next}) lessonTimes(Iterable<Entry> entries, DateTime now) {
  final midnight = DateTime(now.year, now.month, now.day + 1);
  Entry? current;
  Entry? next;
  for (final entry in entries) {
    final DateTime? start = entry.start;
    if (entry.kind != 'lesson' || entry.deleted || entry.hidden || entry.data['sourceStatus'] == 'cancelled' || start == null || !start.isBefore(midnight)) {
      continue;
    }
    if (start.isAfter(now)) {
      if (next == null || start.isBefore(next.start!)) {
        next = entry;
      }
    } else {
      final DateTime end = DateTime.tryParse(entry.data['end'] as String? ?? '') ?? start.add(const Duration(hours: 1));
      if (now.isBefore(end) && (current == null || start.isBefore(current.start!))) {
        current = entry;
      }
    }
  }
  return (current: current, next: next);
}
