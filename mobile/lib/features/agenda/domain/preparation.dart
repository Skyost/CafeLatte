import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';

/// One private task with the entry and local start time shown beside it.
typedef PreparationTask = ({Entry entry, DateTime start, String id, String text, bool done});

/// Collects checklists starting in [from, until), preserving the order within each entry.
List<PreparationTask> preparationsBetween(Iterable<Entry> entries, DateTime from, DateTime until) {
  final List<Entry> scheduled = entries.where((entry) {
    final DateTime? start = entry.start;
    return !entry.deleted &&
        const {'lesson', 'meeting', 'council'}.contains(entry.kind) &&
        entry.data['sourceStatus'] != 'cancelled' &&
        start != null &&
        !start.isBefore(from) &&
        start.isBefore(until);
  }).toList()..sort((a, b) => a.start!.compareTo(b.start!));
  return [
    for (final Entry entry in scheduled)
      for (final Json todo in (entry.data['todos'] as List<dynamic>? ?? []).whereType<Json>())
        if (todo case {'id': final String id, 'text': final String text, 'done': final bool done}) (entry: entry, start: entry.start!, id: id, text: text, done: done),
  ];
}
