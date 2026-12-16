import 'dart:math';

import 'package:cafe_latte/features/notebook/data/entry.dart';

/// An entry placed in one day column of the weekly timetable, in minutes since midnight.
class TimetableSlot {
  /// Creates a slot of [entry] between [start] and [end].
  const TimetableSlot({
    required this.entry,
    required this.start,
    required this.end,
    required this.lane,
    required this.lanes,
  });

  /// Entry shown in the slot.
  final Entry entry;

  /// Minute of the day where the slot begins, 0 for an entry carried over from the previous day.
  final int start;

  /// Minute of the day where the slot ends, 1440 for an entry running past midnight.
  final int end;

  /// Side-by-side position among overlapping entries, from 0.
  final int lane;

  /// Number of side-by-side positions shared by the overlapping entries.
  final int lanes;
}

/// Shortest height given to an entry, so that the title of a task or a brief event fits, as on the web timetable.
const int minimumSlotMinutes = 30;

/// Places the [entries] occurring on [day] in the timetable, as the web notebook does.
///
/// Entries crossing midnight are clipped to the day. Overlapping entries share the column width: each takes the first
/// free lane, and every entry of a group of overlaps gets the same number of lanes.
List<TimetableSlot> layoutTimetableDay(Iterable<Entry> entries, DateTime day) {
  final DateTime midnight = DateTime(day.year, day.month, day.day);
  final DateTime next = DateTime(day.year, day.month, day.day + 1);
  int minute(DateTime time) => !time.isAfter(midnight)
      ? 0
      : !time.isBefore(next)
      ? 1440
      : time.hour * 60 + time.minute;
  final List<({Entry entry, int start, int end})> periods = [];
  for (final Entry entry in entries) {
    final DateTime? start = entry.start;
    if (start == null || !occursOn(entry, day)) {
      continue;
    }
    final int from = minute(start);
    final DateTime? end = DateTime.tryParse(entry.data['end'] as String? ?? '')?.toLocal();
    final int until = end == null ? from : minute(end);
    periods.add((entry: entry, start: from, end: min(1440, max(from + minimumSlotMinutes, until))));
  }
  periods.sort((a, b) => compareSchedule(a.entry, b.entry));
  final List<TimetableSlot> slots = [];
  List<({Entry entry, int start, int end, int lane})> group = [];
  List<int> laneEnds = [];
  void closeGroup() {
    slots.addAll([
      for (final period in group) TimetableSlot(entry: period.entry, start: period.start, end: period.end, lane: period.lane, lanes: laneEnds.length),
    ]);
    group = [];
    laneEnds = [];
  }

  for (final period in periods) {
    if (laneEnds.every((end) => end <= period.start)) {
      closeGroup();
    }
    final int free = laneEnds.indexWhere((end) => end <= period.start);
    final int lane = free < 0 ? laneEnds.length : free;
    if (free < 0) {
      laneEnds.add(period.end);
    } else {
      laneEnds[lane] = period.end;
    }
    group.add((entry: period.entry, start: period.start, end: period.end, lane: lane));
  }
  closeGroup();
  return slots;
}
