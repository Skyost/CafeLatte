import 'dart:convert';
import 'dart:ui' show Color;

import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_visibility.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:crypto/crypto.dart';
import 'package:eventide/eventide.dart';
import 'package:sqlite3/sqlite3.dart' show ResultSet;

/// Dated notebook kinds which can be copied to the phone.
final Map<String, String> calendarTypes = {
  'lesson': translations.common.lessons,
  'meeting': translations.deviceCalendar.events,
  'council': translations.deviceCalendar.councils,
  'task': translations.deviceCalendar.tasks,
};

/// Projects opted-in notebook entries into a dedicated native calendar.
class DeviceCalendar {
  /// Creates the calendar copy for [store], using the phone calendar unless [native] is given.
  DeviceCalendar({required this.store, Eventide? native}) : native = native ?? const Eventide() {
    store.db.execute('''CREATE TABLE IF NOT EXISTS phone_calendar_events (
      scope TEXT NOT NULL, entry_id TEXT NOT NULL, native_id TEXT, body TEXT NOT NULL,
      PRIMARY KEY(scope, entry_id))''');
  }

  /// Notebook whose entries are copied.
  final AgendaStore store;

  /// Phone calendar access.
  final Eventide native;

  String? _read(String key) =>
      store.db.select(
            'SELECT value FROM preferences WHERE key=?',
            [key],
          ).firstOrNull?['value']
          as String?;

  void _write(String key, String? value) {
    if (value == null) {
      store.db.execute('DELETE FROM preferences WHERE key=?', [key]);
    } else {
      store.db.execute('INSERT OR REPLACE INTO preferences VALUES(?,?)', [
        key,
        value,
      ]);
    }
  }

  /// The selection belongs to this notebook on this device.
  Set<String> selection(String scope) => (jsonDecode(_read('calendar.types.$scope') ?? '[]') as List).cast<String>().toSet();

  /// A failed native operation can be resumed from the calendar settings.
  String? warning(String scope) => _read('calendar.warning.$scope');

  /// Remembers the entry kinds copied for a notebook.
  void setSelection(String scope, Set<String> kinds) {
    final List<String> selected = calendarTypes.keys.where(kinds.contains).toList();
    _write(
      'calendar.types.$scope',
      selected.isEmpty ? null : jsonEncode(selected),
    );
  }

  bool _hasCopies(String scope) => store.db.select(
    'SELECT 1 FROM phone_calendar_events WHERE scope=? LIMIT 1',
    [scope],
  ).isNotEmpty;

  /// A never-enabled calendar does not need a platform call or a permission prompt.
  bool needsSync(String scope) => _read('calendar.types.$scope') != null || _hasCopies(scope);

  /// Refresh on a single serialized queue. Retry also repairs manually removed copies.
  Future<void> sync(String scope, {bool retry = false}) async {
    if (!retry && warning(scope) != null) {
      return;
    }
    try {
      if (needsSync(scope)) {
        await _apply(scope, retry);
      }
      _write('calendar.warning.$scope', null);
    } on ETNotFoundException {
      _write(
        'calendar.warning.$scope',
        translations.deviceCalendar.calendarMissing,
      );
    } on ETPermissionException {
      _write(
        'calendar.warning.$scope',
        translations.deviceCalendar.calendarPermission,
      );
    } catch (_) {
      _write(
        'calendar.warning.$scope',
        translations.deviceCalendar.calendarFailed,
      );
    }
  }

  Future<void> _apply(String scope, bool repair) async {
    final Set<String> selected = selection(scope);
    final String? calendarId = _read('calendar.destination');
    final Iterable<ETCalendar> calendars = await native.retrieveCalendars(
      onlyWritableCalendars: false,
    );
    ETCalendar? destination = calendars.where((c) => c.id == calendarId).firstOrNull;
    if (destination == null) {
      // A temporarily unavailable account can hide its calendar. Keep the links
      // until the user has had a chance to restore access or request a replacement.
      if (calendarId != null && !repair) {
        throw const ETNotFoundException(message: 'Calendar unavailable');
      }
      if (selected.isEmpty) {
        store.db.execute('DELETE FROM phone_calendar_events WHERE scope=?', [
          scope,
        ]);
        return;
      }
      destination = await native.createCalendar(
        title: translations.common.appName,
        color: const Color(0xff5b5037),
      );
      store.db.execute('BEGIN');
      try {
        // Only a confirmed replacement invalidates native IDs from the old calendar.
        store.db.execute('DELETE FROM phone_calendar_events');
        _write('calendar.destination', destination.id);
        store.db.execute('COMMIT');
      } catch (_) {
        store.db.execute('ROLLBACK');
        rethrow;
      }
    }
    if (!destination.isWritable) {
      throw StateError('Read-only calendar');
    }

    final Map<String, _Appointment> wanted = {};
    for (final Entry entry in applyLessonVisibility(store.list(scope))) {
      final DateTime? start = entry.start;
      if (!selected.contains(entry.kind) || start == null || entry.deleted || entry.hidden || entry.data['sourceCalendarKind'] == 'excluded') {
        continue;
      }
      final DateTime? end = DateTime.tryParse(entry.data['end'] as String? ?? '');
      final String ref = sha256.convert(utf8.encode(jsonEncode([scope, entry.id]))).toString().substring(0, 24);
      final String group = (entry.data['group'] as String? ?? '').trim();
      final String? status = entry.timetableNotice ?? (entry.kind == 'task' && entry.data['done'] == true ? translations.common.done : null);
      wanted[entry.id] = _Appointment(
        title: [?status, entry.title].join(' · '),
        start: start.millisecondsSinceEpoch,
        end: (end != null && end.isAfter(start) ? end : start.add(const Duration(minutes: 1))).millisecondsSinceEpoch,
        location: entry.data['location'] as String? ?? '',
        description: [
          if (group.isNotEmpty) group,
          translations.deviceCalendar.reference(ref: ref),
        ].join('\n'),
      );
    }

    final ResultSet saved = store.db.select(
      'SELECT * FROM phone_calendar_events WHERE scope=?',
      [scope],
    );
    for (final row in saved) {
      final String id = row['entry_id'] as String;
      final String body = row['body'] as String;
      final _Appointment? next = wanted.remove(id);
      String? nativeId = row['native_id'] as String?;
      if (nativeId == null) {
        // The OS may have committed a creation before its identifier reached SQLite.
        final _Appointment previous = _Appointment.decode(body);
        final Iterable<ETEvent> matches = await native.retrieveEvents(
          calendarId: destination.id,
          startDate: DateTime.fromMillisecondsSinceEpoch(previous.start - 1000),
          endDate: DateTime.fromMillisecondsSinceEpoch(previous.end + 1000),
        );
        final String marker = previous.description.split('\n').last;
        nativeId = matches.where((e) => e.description?.split('\n').last == marker).firstOrNull?.id;
        if (nativeId != null) {
          _record(scope, id, nativeId, body);
        }
      }
      if (next == null) {
        if (nativeId != null) {
          try {
            await native.deleteEvent(eventId: nativeId);
          } on ETNotFoundException {
            // The user already removed the exported copy.
          }
        }
        store.db.execute(
          'DELETE FROM phone_calendar_events WHERE scope=? AND entry_id=?',
          [scope, id],
        );
      } else if (nativeId == null) {
        await _create(scope, id, destination.id, next);
      } else if (repair || next.encode() != body) {
        try {
          final ETEvent updated = await native.updateEvent(
            next.event(destination.id, nativeId),
          );
          _record(scope, id, updated.id, next.encode());
        } on ETNotFoundException {
          await _create(scope, id, destination.id, next);
        }
      }
    }
    for (final MapEntry<String, _Appointment> item in wanted.entries) {
      await _create(scope, item.key, destination.id, item.value);
    }
  }

  void _record(String scope, String id, String? nativeId, String body) => store.db.execute(
    'INSERT OR REPLACE INTO phone_calendar_events VALUES(?,?,?,?)',
    [scope, id, nativeId, body],
  );

  Future<void> _create(
    String scope,
    String id,
    String destination,
    _Appointment next,
  ) async {
    final String body = next.encode();
    _record(scope, id, null, body);
    final ETEvent event = next.event(destination, '');
    final ETEvent created = await native.createEvent(
      calendarId: destination,
      title: event.title,
      startDate: event.startDate,
      endDate: event.endDate,
      description: event.description,
      location: event.location,
    );
    _record(scope, id, created.id, body);
  }
}

/// Only these agenda fields leave the notebook. Journal text and attachments stay private.
class _Appointment {
  const _Appointment({
    required this.title,
    required this.start,
    required this.end,
    required this.location,
    required this.description,
  });

  final String title;
  final String location;
  final String description;
  final int start;
  final int end;

  String encode() => jsonEncode([title, start, end, location, description]);

  factory _Appointment.decode(String body) {
    final List<dynamic> fields = jsonDecode(body) as List;
    return _Appointment(
      title: fields[0] as String,
      start: fields[1] as int,
      end: fields[2] as int,
      location: fields[3] as String,
      description: fields[4] as String,
    );
  }

  ETEvent event(String calendarId, String id) => ETEvent(
    id: id,
    calendarId: calendarId,
    title: title,
    startDate: DateTime.fromMillisecondsSinceEpoch(start),
    endDate: DateTime.fromMillisecondsSinceEpoch(end),
    location: location,
    description: description,
    isAllDay: false,
  );
}
