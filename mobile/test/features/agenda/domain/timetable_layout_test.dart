import 'package:cafe_latte/features/agenda/domain/timetable_layout.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';

/// Creates a lesson between [start] and [end], given as local times.
Entry _lesson(String id, String start, [String? end]) => Entry(
  id: id,
  data: {'kind': 'lesson', 'title': id, 'start': start, 'end': ?end},
  revision: 1,
  dirty: false,
  deleted: false,
  generation: 0,
  conflict: null,
);

void main() {
  final DateTime monday = DateTime(2026, 11, 23);

  test('le remplacement précède le cours annulé quel que soit l’ordre de synchronisation', () {
    final Entry active = _lesson('b', '2026-11-23T08:00');
    final Entry cancelled = _lesson('a', '2026-11-23T08:00')..data['sourceStatus'] = 'cancelled';
    for (final entries in [
      [cancelled, active],
      [active, cancelled],
    ]) {
      final List<TimetableSlot> slots = layoutTimetableDay(entries, monday);
      check(slots.first.entry.id).equals('b');
      check(slots.last.lane).equals(1);
    }
  });

  test('les créneaux qui se chevauchent se partagent la colonne, les autres la prennent entière', () {
    final List<TimetableSlot> slots = layoutTimetableDay([
      _lesson('a', '2026-11-23T08:00', '2026-11-23T10:00'),
      _lesson('b', '2026-11-23T09:00', '2026-11-23T10:00'),
      _lesson('c', '2026-11-23T10:00', '2026-11-23T11:00'),
      _lesson('d', '2026-11-24T08:00', '2026-11-24T09:00'),
    ], monday);
    check([for (final s in slots) (s.entry.id, s.start, s.end, s.lane, s.lanes)]).deepEquals([
      ('a', 480, 600, 0, 2),
      ('b', 540, 600, 1, 2),
      ('c', 600, 660, 0, 1),
    ]);
  });

  test('un événement de nuit est coupé à minuit et un rappel ponctuel reste lisible', () {
    final Entry night = _lesson('nuit', '2026-11-22T22:00', '2026-11-23T02:00');
    final Entry task = _lesson('tâche', '2026-11-23T23:55');
    final List<TimetableSlot> monday0 = layoutTimetableDay([night, task], monday);
    check([for (final s in monday0) (s.entry.id, s.start, s.end)]).deepEquals([
      ('nuit', 0, 120),
      ('tâche', 1435, 1440),
    ]);
    check(layoutTimetableDay([night], DateTime(2026, 11, 22)).single.end).equals(1440);
  });
}
