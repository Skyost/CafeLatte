import 'dart:convert';
import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_visibility.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:crypto/crypto.dart';

/// Fields that remain meaningful in another notebook, independently of its linked accounts.
const _fields = {
  'courseId',
  'levelId',
  'chapterId',
  'kind',
  'title',
  'url',
  'start',
  'end',
  'group',
  'location',
  'lessonTitle',
  'content',
  'contentOps',
  'attachments',
  'additionalContents',
  'assignments',
  'homework',
  'todos',
  'done',
  'hidden',
  'visibilitySchool',
  'reminderMinutes',
  'layout',
  'lessonCategories',
  'categoryOptions',
  'categoryDrafts',
  'plannedCategory',
  'sourceStatus',
  'sourceStatusLabel',
};
final _uuid = RegExp(
  r'^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$',
  caseSensitive: false,
);
final _digest = RegExp(r'^[0-9a-f]{64}$');
const int _fileLimit = 8 * 1024 * 1024;
Json _portable(Json data) => {
  for (final key in _fields)
    if (data[key] != null) key: data[key],
  if (data['kind'] == 'lesson' && visibilitySchool(data).isNotEmpty) 'visibilitySchool': visibilitySchool(data),
};

/// Visit each stored file in a lesson, its additional contents and its assignments.
Set<String> notebookFileIds(Iterable<Json> items) => {
  for (final row in items)
    for (final block in [
      row['data'],
      ...?(row['data']['additionalContents'] as List<dynamic>?),
      ...?(row['data']['assignments'] as List<dynamic>?),
    ])
      for (final file in (block['attachments'] ?? []) as List<dynamic>)
        if (file['fileId'] is String) file['fileId'] as String,
};

void _require(bool valid) {
  if (!valid) {
    throw FormatException(translations.backup.invalidEntry);
  }
}

bool _url(dynamic value) {
  final Uri? uri = value is String ? Uri.tryParse(value) : null;
  return value is String && value.length <= 4096 && uri != null && ['http', 'https'].contains(uri.scheme) && uri.host.isNotEmpty && uri.userInfo.isEmpty;
}

void _document(dynamic ops) {
  _require(ops is List && ops.isNotEmpty && ops.length <= 6000);
  for (final op in ops as List<dynamic>) {
    _require(
      op is Json && op['insert'] is String && op.keys.every((k) => k == 'insert' || k == 'attributes'),
    );
    final dynamic marks = op['attributes'];
    if (marks != null) {
      _require(
        marks is Json &&
            marks.entries.every(
              (m) => switch (m.key) {
                'bold' || 'italic' || 'strike' || 'underline' => m.value == true,
                'color' || 'background' => m.value is String && RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(m.value as String),
                'align' => ['left', 'center', 'right', 'justify'].contains(m.value),
                'script' => ['sub', 'super'].contains(m.value),
                'list' => ['bullet', 'ordered'].contains(m.value),
                'header' => [1, 2, 3].contains(m.value),
                _ => false,
              },
            ),
      );
    }
  }
  _require((ops.last['insert'] as String).endsWith('\n'));
}

void _attachments(dynamic rows, {bool portableOnly = false}) {
  _require(rows is List && rows.length <= 100);
  for (final a in rows as List<dynamic>) {
    _require(
      a is Json && a['label'] is String && a['label'].trim().isNotEmpty as bool && (a['label'].length <= 500) as bool,
    );
    _require([a['fileId'], a['url'], a['providerName']].nonNulls.length == 1);
    _require(!portableOnly || a['providerName'] == null && a['libraryId'] == null);
    if (a['fileId'] != null) {
      _require(a['fileId'] is String && _digest.hasMatch(a['fileId'] as String));
    }
    if (a['url'] != null) {
      _require(_url(a['url']));
    }
    if (a['libraryId'] case final Object id) {
      _require(id is String && id.isNotEmpty && id.length <= 256 && !RegExp(r'[\s\x00-\x1f]').hasMatch(id) && a['fileId'] == null);
    }
    if (a['providerName'] != null) {
      _require(
        a['providerName'] is String && a['providerName'].trim().isNotEmpty as bool && (a['providerName'].length <= 500) as bool,
      );
    }
  }
}

void _validate(Json data) {
  final dynamic kind = data['kind'];
  _require(kinds.containsKey(kind) || kind == 'link' || kind == 'lessonVisibility' || const {'course', 'courseClass', 'courseChapter', 'courseLevel'}.contains(kind));
  for (final key in ['courseId', 'levelId', 'chapterId']) {
    _require(data[key] == null || data[key] is String && _uuid.hasMatch(data[key] as String));
  }
  if (kind == 'courseChapter' || kind == 'courseClass') {
    _require(data['levelId'] != null);
  }
  if (kind == 'lessonVisibility' || data['visibilitySchool'] != null) {
    _require(data['visibilitySchool'] is String && (data['visibilitySchool'] as String).length <= 2048);
  }
  _require(
    data['title'] is String && data['title'].trim().isNotEmpty as bool && (data['title'].length <= 300) as bool,
  );
  if (data['sourceStatusLabel'] case final Object label) {
    _require(label is String && label.length <= 200);
  }
  if (kind == 'link') {
    _require(_url(data['url']));
  }
  for (final key in [
    'group',
    'location',
    'lessonTitle',
    'homework',
    'content',
    'sourceStatus',
  ]) {
    if (data[key] != null) {
      _require(
        data[key] is String && (data[key].length <= (key == 'lessonTitle' ? 1000 : 32000)) as bool,
      );
    }
  }
  for (final key in ['hidden', 'done']) {
    if (data[key] != null) {
      _require(data[key] is bool);
    }
  }
  for (final key in ['start', 'end']) {
    final dynamic time = data[key];
    if (time != null) {
      _require(
        time is String && RegExp(r'^\d{4}-\d\d-\d\dT.*(?:Z|[+-]\d\d:\d\d)$').hasMatch(time) && DateTime.tryParse(time) != null,
      );
    }
  }
  if (['lesson', 'meeting', 'council'].contains(kind)) {
    _require(data['start'] != null);
  }
  if (data['end'] != null) {
    _require(
      data['start'] != null && !DateTime.parse(data['end'] as String).isBefore(DateTime.parse(data['start'] as String)),
    );
  }
  final dynamic minutes = data['reminderMinutes'];
  _require(
    minutes == null || (minutes is int && minutes >= 0 && minutes <= 43200),
  );
  if (data['contentOps'] != null) {
    _document(data['contentOps']);
  }
  if (data['attachments'] != null) {
    _attachments(data['attachments'], portableOnly: kind == 'course');
  }
  const limits = {
    'additionalContents': 99,
    'assignments': 250,
    'todos': 300,
    'lessonCategories': 100,
    'categoryOptions': 250,
  };
  for (final MapEntry<String, int> limit in limits.entries) {
    final dynamic rows = data[limit.key];
    if (rows != null) {
      _require(rows is List && rows.length <= limit.value);
    }
  }
  bool validName(dynamic value) => value is String && value.trim().isNotEmpty && value.length <= 200;
  _require(data['plannedCategory'] == null || validName(data['plannedCategory']));
  for (final block in (data['additionalContents'] ?? []) as List<dynamic>) {
    _require(
      block is Json && block['title'] is String && (block['title'].length <= 1000) as bool && (block['id'] == null || (block['id'] is String && (block['id'].length <= 300) as bool)),
    );
    _require(block['plannedCategory'] == null || validName(block['plannedCategory']));
    _document(block['ops']);
    _attachments(block['attachments'], portableOnly: kind == 'course');
  }
  for (final work in (data['assignments'] ?? []) as List<dynamic>) {
    _require(
      work is Json &&
          work['text'] is String &&
          (work['text'].length <= 32000) as bool &&
          (work['due'] == null || (work['due'] is String && (work['due'].length <= 300) as bool)) &&
          (work['id'] == null || (work['id'] is String && (work['id'].length <= 300) as bool)),
    );
    if (work['attachments'] != null) {
      _attachments(work['attachments'], portableOnly: kind == 'course');
    }
  }
  for (final todo in (data['todos'] ?? []) as List<dynamic>) {
    _require(
      todo is Json && todo['id'] is String && todo['text'] is String && todo['done'] is bool,
    );
  }
  final categoryKey = RegExp(r'^[a-f0-9]{1,8}$');
  for (final category in (data['lessonCategories'] ?? []) as List<dynamic>) {
    _require(
      category is Json &&
          category['key'] is String &&
          categoryKey.hasMatch(category['key'] as String) &&
          category['title'] is String &&
          (category['title'].length <= 1000) as bool &&
          validName(category['name']),
    );
  }
  final options = <String>{};
  for (final option in (data['categoryOptions'] ?? []) as List<dynamic>) {
    _require(validName(option) && options.add(option as String));
  }
  final dynamic drafts = data['categoryDrafts'];
  if (drafts != null) {
    _require(
      drafts is Json &&
          drafts.length <= 100 &&
          drafts.entries.every(
            (e) => (e.key == 'single' || categoryKey.hasMatch(e.key)) && validName(e.value),
          ),
    );
  }
  if (kind == 'board') {
    _require(data['layout'] is Json);
    final Json layout = data['layout'] as Json;
    _require(
      layout['columns'] is int && [1, 2, 3].contains(layout['columns']) && layout['widgets'] is List && (layout['widgets'].length <= 64) as bool,
    );
    _require(
      layout['background'] == null || ['bing', 'nasa', 'met', 'cleveland', 'chalk', 'slate'].contains(layout['background']),
    );
    _require(!layout.containsKey('backgroundFit') || ['cover', 'contain'].contains(layout['backgroundFit']));
    _require(!layout.containsKey('showModuleTitles') || layout['showModuleTitles'] is bool);
    _require(!layout.containsKey('snap') || layout['snap'] is bool);
    _require(
      !layout.containsKey('cardOpacity') ||
          switch (layout['cardOpacity']) {
            int value => value >= 40 && value <= 100,
            _ => false,
          },
    );
    _require(!layout.containsKey('mode') || ['grid', 'free'].contains(layout['mode']));
    final Set<String> ids = {};
    for (final value in layout['widgets'] as List<dynamic>) {
      _require(value is Json);
      final Json widget = value as Json;
      _require(
        widget['id'] is String && widget['id'].isNotEmpty as bool && ids.add(widget['id'] as String) && boardModuleTypes.contains(widget['type']),
      );
      _require(
        widget['text'] == null || (widget['text'] is String && (widget['text'].length <= 3000) as bool),
      );
      _require(!widget.containsKey('voice') || ['silent', 'whisper', 'discussion'].contains(widget['voice']));
      _require(!widget.containsKey('showSeconds') || widget['showSeconds'] is bool);
      final dynamic drawn = widget['drawn'];
      _require(!widget.containsKey('drawn') || (drawn is List && drawn.length <= 1500 && drawn.every((entry) => entry is String) && drawn.join('\n').length <= 3000));
      final dynamic url = widget['url'];
      _require(!widget.containsKey('url') || (url is String && url.length <= 2000 && _url(url)));
      _require(!widget.containsKey('date') || parseDay(widget['date']) != null);
      _require(!widget.containsKey('groupBy') || ['count', 'size'].contains(widget['groupBy']));
      final dynamic groupValue = widget['groupValue'];
      _require(!widget.containsKey('groupValue') || (groupValue is int && groupValue >= 2 && groupValue <= 30));
      final dynamic groups = widget['groups'];
      _require(
        !widget.containsKey('groups') ||
            (groups is List &&
                groups.length <= 100 &&
                groups.every((group) => group is List && group.every((name) => name is String)) &&
                groups.expand((group) => group as List).join('\n').length <= 3000),
      );
      final dynamic step = widget['step'];
      _require(!widget.containsKey('step') || (step is int && step >= 0 && step <= 300));
      _require(!widget.containsKey('span') || (widget['span'] is int && [1, 2, 3].contains(widget['span'])));
      _require(!widget.containsKey('newRow') || widget['newRow'] is bool);
      _require(!widget.containsKey('frame') || validBoardFrame(widget['frame']));
      _require(!widget.containsKey('seconds') || widget['seconds'] is int);
      _require(validTimerDuration(widget['minutes'] ?? 5, widget['seconds'] ?? 0));
    }
  }
  _require(jsonEncode(data).length <= 65000);
}

void _verifyFile(String id, Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > _fileLimit || sha256.convert(bytes).toString() != id) {
    throw FormatException(
      translations.backup.damagedAttachment,
    );
  }
}

/// Portable JSON shared with the web account page. Credentials and synchronization state are excluded.
class NotebookArchive {
  NotebookArchive._({required this.items, required this.files});

  /// Validated notebook entries.
  final List<Json> items;

  /// Attachments, by file identifier.
  final Map<String, Uint8List> files;

  /// Encodes [entries] and their attachments, reading uncached files with [readFile].
  static Future<Uint8List> export(
    List<Entry> entries,
    Future<Uint8List> Function(String) readFile,
  ) async {
    final List<Map<String, Object>> rows = [
      for (final entry in entries)
        if (!entry.deleted && entry.data['sourceCalendarKind'] != 'excluded') {'id': entry.id, 'data': _portable(entry.data)},
    ];
    for (final row in rows) {
      _require(row['id'] is String && _uuid.hasMatch(row['id'] as String));
      _validate(row['data'] as Json);
    }
    final Map<String, String> files = {};
    for (final String id in notebookFileIds(rows)) {
      final Uint8List bytes = await readFile(id);
      _verifyFile(id, bytes);
      files[id] = base64Encode(bytes);
    }
    return utf8.encode(
      jsonEncode({
        'format': 'cafe-latte',
        'version': 1,
        'items': rows,
        'files': files,
      }),
    );
  }

  /// Verify the entire archive before changing local storage.
  factory NotebookArchive.read(Uint8List bytes) {
    final dynamic raw = jsonDecode(utf8.decode(bytes));
    if (raw is! Json || raw['format'] != 'cafe-latte' || raw['version'] != 1 || raw['items'] is! List || raw['files'] is! Json) {
      throw FormatException(
        translations.backup.unsupportedFormat,
      );
    }
    final List<Json> items = [];
    final Set<String> ids = {};
    for (final row in raw['items'] as List<dynamic>) {
      _require(
        row is Json && row['id'] is String && _uuid.hasMatch(row['id'] as String) && ids.add(row['id'] as String) && row['data'] is Json,
      );
      final Json data = _portable(row['data'] as Json);
      _validate(data);
      items.add({'id': row['id'], 'data': data});
    }
    final Map<String, Uint8List> files = {};
    for (final String id in notebookFileIds(items)) {
      final dynamic encoded = raw['files'][id];
      if (encoded is! String || encoded.length > 4 * ((_fileLimit + 2) ~/ 3)) {
        throw FormatException(
          translations.backup.missingAttachment,
        );
      }
      final Uint8List content = base64Decode(encoded);
      _verifyFile(id, content);
      files[id] = content;
    }
    if (files.length != raw['files'].length) {
      throw FormatException(
        translations.backup.inconsistentAttachments,
      );
    }
    return NotebookArchive._(items: items, files: files);
  }

  /// Entries cleared at the end of a school year are never brought back by an older backup.
  static bool _erased(Entry? old) => old != null && old.deleted && old.data['annualReset'] == true;

  /// Counts the archived entries that the server cleared at the end of a school year.
  int erasedCount(AgendaStore store, String scope) => items.where((i) => _erased(store.get(scope, i['id'] as String))).length;

  /// Merge into the device's normal offline queue. A failed restore rolls back files and entries together.
  int restore(AgendaStore store, String scope) {
    store.db.execute('BEGIN IMMEDIATE');
    try {
      final List<Json> missing = items.where((i) {
        final Entry? old = store.get(scope, i['id'] as String);
        return old == null || (old.deleted && old.conflict == null && !_erased(old));
      }).toList();
      for (final String id in notebookFileIds(missing)) {
        store.cacheFile(scope, id, files[id]!);
        // A previous remote copy may have been pruned while the entry was deleted.
        store.db.execute(
          'UPDATE lesson_files SET sent=0 WHERE scope=? AND id=?',
          [scope, id],
        );
      }
      for (final row in missing) {
        store.edit(
          scope,
          row['id'] as String,
          row['data'] as Json,
          expectedGeneration: store.get(scope, row['id'] as String)?.generation,
        );
      }
      store.db.execute('COMMIT');
      return missing.length;
    } catch (_) {
      store.db.execute('ROLLBACK');
      rethrow;
    }
  }
}
