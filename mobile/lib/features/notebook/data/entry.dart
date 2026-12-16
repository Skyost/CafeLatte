import 'dart:convert';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/lesson_parts.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:sqlite3/sqlite3.dart';

/// Whether PRONOTE has explicitly disabled edits for this lesson.
bool journalIsReadOnly(Object? access) => access == 'locked';

/// Whether a linked lesson can be sent from a connected notebook.
bool canSendJournal(Json data) =>
    data['kind'] == 'lesson' &&
    !journalIsReadOnly(data['journalAccess']) &&
    data['sourceStatus'] != 'absent' &&
    data['sourceStatus'] != 'cancelled' &&
    data['schoolId'] is String &&
    (data['schoolId'] as String).isNotEmpty;

/// Whether a lesson has content of its own: a title, some text or a document, in any of its blocks.
bool hasLessonContent(Json data) =>
    data['kind'] == 'lesson' &&
    ((data['lessonTitle'] as String? ?? '').trim().isNotEmpty ||
        lessonBody(data).trim().isNotEmpty ||
        (data['attachments'] as List? ?? []).isNotEmpty ||
        (data['additionalContents'] as List? ?? []).whereType<Map<dynamic, dynamic>>().any((block) => (block['attachments'] as List? ?? []).isNotEmpty));

/// Assemble a plain-text preview of all content blocks.
String lessonBody(Json data) {
  final parts = <String>[data['content'] as String? ?? ''];
  for (final Map<dynamic, dynamic> block in (data['additionalContents'] as List<dynamic>? ?? []).whereType<Map<dynamic, dynamic>>()) {
    final List<dynamic> ops = block['ops'] as List? ?? [];
    final String text = ops.map((op) => op['insert'] as String).join().replaceFirst(RegExp(r'\n$'), '');
    parts.add(
      [
        block['title'],
        text,
      ].whereType<String>().where((s) => s.isNotEmpty).join('\n'),
    );
  }
  return parts.where((s) => s.isNotEmpty).join('\n\n');
}

/// Return structured homework when current, otherwise preserve the plain-text entry.
/// Each homework is a copy with its own list of documents, so that the editor can change it in place.
List<Assignment> courseAssignments(Json data) {
  final dynamic raw = data['assignments'];
  final String text = data['homework'] as String? ?? '';
  if (raw is List) {
    final List<Assignment> list = [
      for (final Map<dynamic, dynamic> row in raw.whereType<Map<dynamic, dynamic>>())
        Assignment({
          ...Map<String, dynamic>.from(row),
          'attachments': <LessonFile>[for (final file in row['attachments'] as List<dynamic>? ?? []) LessonFile(Map<String, dynamic>.from(file as Map<dynamic, dynamic>))],
        }),
    ];
    if (!data.containsKey('homework') || list.map((r) => r.text).join('\n\n') == text) {
      return list;
    }
  }
  return text.isEmpty
      ? []
      : [
          Assignment({'text': text, 'attachments': <LessonFile>[]}),
        ];
}

/// Names of the entry kinds.
final Map<String, String> kinds = {
  'lesson': translations.common.lessons,
  // Both stored kinds represent an event in the agenda.
  'meeting': translations.notebook.event,
  'council': translations.notebook.event,
  'task': translations.notebook.task,
  'note': translations.notebook.note,
  'board': translations.common.classBoard,
};

/// Entry kinds that have a date and appear in the agenda.
const timedKinds = {'lesson', 'meeting', 'council', 'task'};

/// One account-scoped notebook row and its offline synchronization state.
class Entry {
  /// Creates an entry from its stored state.
  Entry({
    required this.id,
    required this.data,
    required this.revision,
    required this.dirty,
    required this.deleted,
    required this.generation,
    required this.conflict,
    this.hiddenByRule = false,
  });

  /// Whether a notebook rule matches the title and school of this lesson.
  final bool hiddenByRule;

  /// Whether the agenda should omit this entry until hidden courses are revealed.
  /// A pending offline preparation stays visible until the server has compared it with PRONOTE.
  bool get hidden => hiddenByRule || data['hidden'] == true || (!dirty && data['hiddenByAbsence'] == true);

  /// Projects a matching rule without writing its result to the individual lesson.
  Entry withVisibilityRule() => Entry(id: id, data: data, revision: revision, dirty: dirty, deleted: deleted, generation: generation, conflict: conflict, hiddenByRule: true);

  /// Stable notebook item identifier.
  final String id;

  /// Editable item payload.
  final Json data;

  /// Last revision acknowledged by the server.
  final int revision;

  /// Counter of edits made on this device, used to detect concurrent changes.
  final int generation;

  /// Whether a local write still awaits synchronization.
  final bool dirty;

  /// Whether the entry was deleted.
  final bool deleted;

  /// Newer remote item retained while local edits still need resolution.
  final Json? conflict;

  /// Teacher-visible title of this entry.
  String get title => data['title'] as String? ?? '';

  /// Displays the lesson subject without repeating the class shown beside it in the timetable.
  String get timetableTitle {
    final String group = (data['group'] as String? ?? '').trim();
    if (kind != 'lesson' || group.isEmpty) {
      return title;
    }
    final String label = title.trimRight();
    final String suffix = ' - $group';
    if (!label.endsWith(suffix)) {
      return title;
    }
    final String subject = label.substring(0, label.length - suffix.length).trimRight();
    return subject.isEmpty ? title : subject;
  }

  /// Use the journal heading when available, otherwise display the subject without its class.
  String get lessonHeading {
    final String heading = (data['lessonTitle'] as String? ?? '').trim();
    return heading.isEmpty ? timetableTitle : heading;
  }

  /// Stored notebook item kind, defaulting to a note for older rows.
  String get kind => data['kind'] as String? ?? 'note';

  /// The latest timetable observation, using the school's own description when supplied.
  String? get timetableNotice {
    if (data['sourceStatus'] == 'absent') {
      return translations.notebook.toCheck;
    }
    if (data['sourceStatusLabel'] case final String label when label.isNotEmpty) {
      return label;
    }
    return data['sourceStatus'] == 'cancelled' ? translations.notebook.cancelled : null;
  }

  /// Display label including the observed or planned lesson category.
  String get agendaKind {
    if (kind == 'lesson') {
      final List<dynamic> blocks = (data['lessonCategories'] as List?) ?? [];
      final Set<String> names = blocks.whereType<Map<dynamic, dynamic>>().map((b) => b['name']).whereType<String>().toSet();
      if (names.isNotEmpty) {
        return names.join(' · ');
      }
      final Set<String> planned = [
        data['plannedCategory'] ?? data['categoryDrafts']?['single'],
        for (final block in (data['additionalContents'] as List? ?? []).whereType<Map<dynamic, dynamic>>()) block['plannedCategory'],
      ].whereType<String>().where((name) => name.isNotEmpty).toSet();
      if (planned.isNotEmpty) {
        return translations.notebook.planned(draft: planned.join(' · '));
      }
    }
    return kinds[kind] ?? '';
  }

  /// Scheduled start in device-local time, if present.
  DateTime? get start => DateTime.tryParse(data['start'] as String? ?? '')?.toLocal();

  /// Decode a persisted SQLite row including any outstanding conflict.
  factory Entry.fromRow(Row row) => Entry(
    id: row['id'] as String,
    data: jsonDecode(row['body'] as String) as Json,
    revision: row['revision'] as int,
    dirty: row['dirty'] == 1,
    deleted: row['deleted'] == 1,
    generation: row['generation'] as int,
    conflict: (row['conflict'] == null ? null : jsonDecode(row['conflict'] as String)) as Json?,
  );
}

/// Orders simultaneous lessons consistently across the agenda, its columns and the PDF.
int compareSchedule(Entry a, Entry b, {bool newestFirst = false}) {
  final int chronology = (a.start?.millisecondsSinceEpoch ?? 0).compareTo(b.start?.millisecondsSinceEpoch ?? 0);
  if (chronology != 0) {
    return newestFirst ? -chronology : chronology;
  }
  final bool cancelled = a.data['sourceStatus'] == 'cancelled';
  if (cancelled != (b.data['sourceStatus'] == 'cancelled')) {
    return cancelled ? 1 : -1;
  }
  return a.id.compareTo(b.id);
}

/// Check whether an entry intersects a particular local calendar day.
bool occursOn(Entry entry, DateTime date) {
  final DateTime? start = entry.start;
  final DateTime? end = DateTime.tryParse(entry.data['end'] as String? ?? '');
  return start != null &&
      start.isBefore(DateTime(date.year, date.month, date.day + 1)) &&
      (!start.isBefore(DateTime(date.year, date.month, date.day)) || (end != null && end.isAfter(DateTime(date.year, date.month, date.day))));
}
