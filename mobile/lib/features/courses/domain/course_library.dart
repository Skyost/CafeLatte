import 'dart:convert';
import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_visibility.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/search/domain/notebook_search.dart' show fold;
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:collection/collection.dart';
import 'package:crypto/crypto.dart';

/// Persistent record kinds included in a portable course library.
const libraryKinds = {'course', 'courseLevel', 'courseChapter', 'courseClass'};

/// Use the journal title when filled in and the timetable subject when the journal has no heading.
String agendaLessonTitle(Entry lesson) {
  final String heading = (lesson.data['lessonTitle'] as String? ?? '').trim();
  return heading.isEmpty ? lesson.title : heading;
}

/// Whether a lesson holds something to keep in the library: content, a document or homework.
bool hasReusableContent(Json data) => data['kind'] == 'lesson' && (hasLessonContent(data) || courseAssignments(data).isNotEmpty);

/// A class label is unique within one school.
String courseClassKey(Json data) => jsonEncode([visibilitySchool(data), (data[data['kind'] == 'courseClass' ? 'title' : 'group'] as String? ?? '').trim()]);

/// Index each agenda occurrence under its reusable course, in chronological order.
Map<String, List<Entry>> courseSessions(Iterable<Entry> rows) {
  final Map<String, List<Entry>> sessions = {};
  for (final row in rows) {
    if (!row.deleted && row.kind == 'lesson' && row.start != null && row.data['courseId'] is String) {
      (sessions[row.data['courseId'] as String] ??= []).add(row);
    }
  }
  for (final List<Entry> group in sessions.values) {
    group.sort((a, b) => a.start!.compareTo(b.start!));
  }
  return sessions;
}

/// Alphabetical collection of teaching material, independent of optional uses in the agenda.
List<Entry> libraryRows(List<Entry> rows, String level) =>
    rows.where((e) => !e.deleted && libraryKinds.contains(e.kind) && (level.isEmpty || e.id == level || e.data['levelId'] == level)).toList()..sort((a, b) => fold(a.title).compareTo(fold(b.title)));

/// Create a reusable copy only after every provider document has been made independent.
Future<Entry> importCourse(Workspace w, Entry lesson) async {
  final Session owner = w.session!;
  void check() {
    if (w.session != owner) {
      throw StateError(translations.common.notebookChanged);
    }
  }

  final String id = notebookSourceId('course-from:${lesson.id}');
  Entry source = w.store.get(owner.scope, lesson.id)!;
  final Entry? existing = w.entries.where((e) => !e.deleted && e.kind == 'course' && e.id == (source.data['courseId'] ?? id)).firstOrNull;
  if (existing != null) {
    if (source.data['courseId'] != existing.id) {
      w.save(source.id, {...source.data, 'courseId': existing.id}, before: source);
    }
    return existing;
  }
  if (!owner.local && source.data['schoolId'] != null && !source.dirty) {
    await w.readLesson(owner, source.id);
    check();
    source = w.store.get(owner.scope, source.id)!;
  }
  final Json data = source.data;
  final Entry? level = w.entries.where((e) => !e.deleted && e.kind == 'courseClass' && courseClassKey(e.data) == courseClassKey(data)).firstOrNull;
  Future<List<Json>> files(dynamic rows) async {
    final List<Json> result = [];
    for (final Json file in (rows as List? ?? []).cast<Json>()) {
      if (file['providerName'] == null) {
        result.add({'label': file['label'], 'url': ?file['url'], 'fileId': ?file['fileId']});
        continue;
      }
      check();
      if (owner.local) {
        throw FormatException(translations.editor.openInTeacherSpace);
      }
      final Json document = await w.api.call(
        owner.origin,
        'integrations/teacher',
        token: owner.token,
        method: 'POST',
        body: {'action': 'resource', 'itemId': source.id, 'name': file['providerName'], 'libraryId': ?file['libraryId']},
      );
      check();
      if (document['url'] case final String url) {
        final Uri? link = Uri.tryParse(url);
        if (link == null || !{'https', 'http'}.contains(link.scheme) || link.host.isEmpty || link.userInfo.isNotEmpty) {
          throw FormatException(translations.common.invalidUrl);
        }
        result.add({'label': file['label'], 'url': url});
      } else {
        if (document['bytes'] is! String) {
          throw FormatException(translations.editor.documentNotSent);
        }
        final Uint8List bytes = base64Decode(document['bytes'] as String);
        if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) {
          throw FormatException(translations.backup.damagedAttachment);
        }
        final String digest = sha256.convert(bytes).toString();
        w.store.cacheFile(owner.scope, digest, bytes);
        result.add({'label': file['label'], 'fileId': digest});
      }
    }
    return result;
  }

  final List<Json> categories = (data['lessonCategories'] as List? ?? []).cast<Json>();
  String? category(int index, String? planned, String? blockId) {
    String? key;
    if (blockId != null) {
      int hash = 2166136261;
      for (final int code in blockId.codeUnits) {
        hash = ((hash ^ code) * 16777619) & 0xffffffff;
      }
      key = hash.toRadixString(16);
    } else if (index < categories.length) {
      key = categories[index]['key'] as String?;
    }
    final Json drafts = data['categoryDrafts'] as Json? ?? {};
    return (drafts[key] ?? planned ?? (index == 0 ? drafts['single'] : null) ?? (index < categories.length ? categories[index]['name'] : null)) as String?;
  }

  final List<Json> blocks = (data['additionalContents'] as List? ?? []).cast<Json>();
  final String title = agendaLessonTitle(source);
  final Json course = {
    'kind': 'course',
    'title': title.length > 300 ? title.substring(0, 300) : title,
    'levelId': ?level?.data['levelId'],
    'lessonTitle': ?data['lessonTitle'],
    'content': data['content'] ?? '',
    'contentOps': ?data['contentOps'],
    'plannedCategory': ?category(0, data['plannedCategory'] as String?, data['contentId'] as String?),
    'attachments': await files(data['attachments']),
    'additionalContents': [
      for (final (i, b) in blocks.indexed)
        {'title': b['title'], 'ops': b['ops'], 'plannedCategory': ?category(i + 1, b['plannedCategory'] as String?, b['id'] as String?), 'attachments': await files(b['attachments'])},
    ],
    'assignments': [
      for (final a in courseAssignments(data)) {'text': a['text'], 'attachments': await files(a['attachments'])},
    ],
  };
  check();
  final Entry? match = matchingCourse(w.entries, course);
  final String target = match?.id ?? id;
  if (match == null) {
    final Entry? previous = w.store.get(owner.scope, id);
    if (previous == null || previous.deleted) {
      w.save(id, course, before: previous);
    }
  }
  w.save(source.id, {...source.data, 'courseId': target}, before: source);
  return w.store.get(owner.scope, target)!;
}

/// Treat identical teaching material at one level as a single course, never matching on the timetable title alone.
Entry? matchingCourse(List<Entry> entries, Json data) {
  if ((data['content'] as String? ?? '').trim().isEmpty &&
      (data['lessonTitle'] as String? ?? '').trim().isEmpty &&
      ['attachments', 'additionalContents', 'assignments'].every((key) => (data[key] as List? ?? []).isEmpty)) {
    return null;
  }
  // Mirrors the web key: the course title and level, then non-empty content blocks and the assigned work.
  String text(dynamic ops) => (ops as List? ?? []).map((op) => op is Json ? op['insert'] : null).whereType<String>().join().replaceFirst(RegExp(r'\n$'), '');
  List<dynamic> block(dynamic title, dynamic category, dynamic ops, dynamic files) => [
    title ?? '',
    if (category case final String name when name.isNotEmpty) name else null,
    ops,
    files ?? [],
  ];
  List<dynamic> key(Json d) {
    final String content = d['content'] as String? ?? '';
    final dynamic ops = d['contentOps'] is List && text(d['contentOps']) == content
        ? d['contentOps']
        : [
            {'insert': '$content\n'},
          ];
    return [
      d['title'],
      d['levelId'],
      [
        for (final List<dynamic> b in [
          block(d['lessonTitle'], d['plannedCategory'], ops, d['attachments']),
          for (final Json extra in (d['additionalContents'] as List? ?? []).cast<Json>()) block(extra['title'], extra['plannedCategory'], extra['ops'], extra['attachments']),
        ])
          if (b[1] != null || (b[0] as String).isNotEmpty || text(b[2]).isNotEmpty || (b[3] as List).isNotEmpty) b,
      ],
      [
        for (final a in courseAssignments(d)) [a['text'], a['due'], a['attachments'] ?? []],
      ],
    ];
  }

  final List<dynamic> incoming = key(data);
  final List<Entry> matches = entries.where((e) => !e.deleted && e.kind == 'course' && const DeepCollectionEquality().equals(key(e.data), incoming)).take(2).toList();
  return matches.length == 1 ? matches.first : null;
}
