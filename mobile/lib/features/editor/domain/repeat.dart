import 'package:cafe_latte/core/utils/json.dart';
import 'package:uuid/uuid.dart';

/// Upper bound on the occurrences created at once, about one school year of weekly lessons.
const repeatLimit = 52;

/// Last day of the current school year, early July.
DateTime defaultRepeatEnd(DateTime from) => DateTime(from.month >= 7 ? from.year + 1 : from.year, 7, 4);

/// Start times of the following occurrences, every given number of weeks until the chosen day.
/// The wall-clock time is kept across daylight saving changes. Skipped weeks do not extend the series.
List<DateTime> repeatedStarts(
  DateTime first,
  int weeks,
  DateTime until, {
  bool Function(DateTime start)? skip,
}) {
  if (weeks <= 0) {
    return [];
  }
  final last = DateTime(until.year, until.month, until.day, 23, 59, 59);
  final starts = <DateTime>[];
  for (var step = 1; starts.length < repeatLimit; step++) {
    final DateTime start = DateTime(
      first.year,
      first.month,
      first.day + step * weeks * 7,
      first.hour,
      first.minute,
    );
    if (start.isAfter(last)) {
      break;
    }
    if (skip?.call(start) == true) {
      continue;
    }
    starts.add(start);
  }
  return starts;
}

/// Fields of an entry that make sense in a copy. School links, provider identities and completion are left out.
Json copyOfEntry(Json data) {
  final dynamic kind = data['kind'] == 'council' ? 'meeting' : data['kind'];
  Json? strip(Object? block) {
    if (block is! Map) {
      return null;
    }
    return Map<String, dynamic>.from(block)..remove('id');
  }

  return {
    'kind': kind,
    'title': data['title'] ?? '',
    for (final key in [
      'group',
      'location',
      'start',
      'end',
      'reminderMinutes',
      'content',
    ])
      if (data[key] != null) key: data[key],
    if (data['todos'] is List)
      'todos': [
        for (final todo in data['todos'] as List)
          if (todo is Map) {'id': const Uuid().v4(), 'text': todo['text'], 'done': false},
      ],
    if (kind == 'lesson') ...{
      for (final key in ['lessonTitle', 'contentOps', 'attachments'])
        if (data[key] != null) key: data[key],
      if (data['additionalContents'] is List)
        'additionalContents': [
          for (final block in data['additionalContents'] as List) ?strip(block),
        ],
      if (data['assignments'] is List)
        'assignments': [
          for (final item in data['assignments'] as List) ?strip(item),
        ],
    },
  };
}
