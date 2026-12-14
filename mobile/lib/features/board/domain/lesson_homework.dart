import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/editor/domain/due_date.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_parts.dart';
import 'package:cafe_latte/features/notebook/data/lesson_visibility.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart';

/// Compare free-form instructions across calendar imports and notebook entries.
String _normalize(String? value) => (value ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// A yearless deadline is on or after the assignment day, even across New Year.
DateTime? _deadline(String? raw, DateTime given) {
  final String value = raw?.trim() ?? '';
  if (!RegExp(r'^\d{1,2}/\d{1,2}$').hasMatch(value)) {
    return parseDueDate(value);
  }
  final DateTime? day = parseDueDate('$value/${given.year}');
  return day == null || day.isBefore(given) ? parseDueDate('$value/${given.year + 1}') : day;
}

/// PRONOTE appends administrative fields and attachment names outside the assignment body.
final RegExp _metadata = RegExp(r'^(accompagnants?|professeurs?|salles?|classes?|matières?|groupes?|parties? de classe)\s*:', caseSensitive: false);
final RegExp _file = RegExp(r'^[^<>:/\\?*|]{1,500}\.(pdf|docx?|od[tps]|xlsx?|pptx?|rtf|txt|csv|zip|sb[23]|ggb|py|png|jpe?g|gif|webp|svg|mp[34]|wav|ogg|mov|webm)$', caseSensitive: false);

/// Extract only work explicitly due at this occurrence. The feed also contains
/// new assignments, lesson content and timetable metadata that must stay private.
Iterable<({String given, Assignment task})> _received(String description) sync* {
  final List<RegExpMatch> headings = RegExp(r'^\s*<strong\b[^>]*>([^<>]{0,500}?)</strong>', multiLine: true, caseSensitive: false).allMatches(description).toList();
  for (final (int index, RegExpMatch heading) in headings.indexed) {
    final String label = parseFragment(heading[1]).text?.replaceAll('\u00a0', ' ').trim() ?? '';
    final String? given = RegExp(r'^donn[ée]e? le\s+(\d[\d/.-]*)\s*:?$', caseSensitive: false).firstMatch(label)?[1];
    if (given == null) {
      continue;
    }
    final int end = index + 1 < headings.length ? headings[index + 1].start : description.length;
    final DocumentFragment body = parseFragment(description.substring(heading.end, end));
    final Assignment task = Assignment.empty();
    // Only trailing text outside the last paragraph can represent bare file names.
    if (body.nodes.lastOrNull case final Text tail when body.nodes.length > 1) {
      final List<String> names = tail.data.split('\n').map((line) => line.trim()).where((line) => line.isNotEmpty && !_metadata.hasMatch(line)).toList();
      if (names.isNotEmpty && names.every(_file.hasMatch)) {
        task.attachments.addAll(names.map((name) => LessonFile({'label': name, 'providerName': name})));
        tail.remove();
      }
    }
    for (final Element element in body.querySelectorAll('script, style')) {
      element.remove();
    }
    for (final Element element in body.querySelectorAll('br, div, p, li')) {
      element.append(Text('\n'));
    }
    task.text = (body.text ?? '').replaceAll('\u00a0', ' ').split('\n').map((line) => line.trim()).where((line) => line.isNotEmpty && !_metadata.hasMatch(line)).join('\n');
    if (task.text.isNotEmpty || task.attachments.isNotEmpty) {
      yield (given: given, task: task);
    }
  }
}

/// Resolve the same work as the web agenda without opening or publishing any journal.
/// A matching dated assignment replaces its calendar copy so documents are preserved.
List<Assignment> homeworkForLesson(Entry lesson, Iterable<Entry> entries) {
  final Json data = lesson.data;
  final List<({String given, Assignment task})> received = _received(data['sourceDescription'] as String? ?? '').toList();
  final List<Assignment> tasks = received.map((row) => row.task).toList();
  final Set<int> matched = {};
  final String group = _normalize(data['group'] as String?);
  final DateTime? start = lesson.start;
  if (start != null && group.isNotEmpty) {
    final DateTime day = DateTime(start.year, start.month, start.day);
    final String school = visibilitySchool(data);
    for (final Entry source in entries) {
      final Json previous = source.data;
      if (source.deleted ||
          source.kind != 'lesson' ||
          source.id == lesson.id ||
          previous['sourceStatus'] == 'cancelled' ||
          previous['assignments'] == null ||
          _normalize(previous['group'] as String?) != group ||
          visibilitySchool(previous) != school) {
        continue;
      }
      final DateTime? date = source.start;
      if (date == null || !date.isBefore(start)) {
        continue;
      }
      final Object? subject = previous['teacherSubject'];
      if (subject != null && data['teacherSubject'] != null && subject != data['teacherSubject']) {
        continue;
      }
      if (subject == null && data['teacherSubject'] == null && previous['sourceId'] != null && data['sourceId'] != null && _normalize(source.title) != _normalize(lesson.title)) {
        continue;
      }
      final DateTime given = DateTime(date.year, date.month, date.day);
      for (final Assignment task in courseAssignments(previous)) {
        if (_deadline(task.due, given) != day) {
          continue;
        }
        final int? index = received.indexed
            .where((pair) {
              final (index, row) = pair;
              return !matched.contains(index) && _deadline(row.given, given) == given && _normalize(row.task.text) == _normalize(task.text);
            })
            .firstOrNull
            ?.$1;
        if (index == null) {
          tasks.add(task);
        } else {
          matched.add(index);
          if (task.attachments.isNotEmpty) {
            tasks[index] = task;
          }
        }
      }
    }
  }
  return tasks;
}
