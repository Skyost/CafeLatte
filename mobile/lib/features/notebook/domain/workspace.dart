import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cafe_latte/core/network/api_exception.dart';
import 'package:cafe_latte/core/utils/background.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/backup/data/notebook_archive.dart';
import 'package:cafe_latte/features/device_calendar/data/device_calendar.dart';
import 'package:cafe_latte/features/device_calendar/domain/device_calendar_sync.dart';
import 'package:cafe_latte/features/editor/data/event_clipboard.dart';
import 'package:cafe_latte/features/journal/data/journal_conflict.dart';
import 'package:cafe_latte/features/journal/domain/journal_status.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_visibility.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/reminders/domain/reminder_scheduler.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:simple_secure_storage/simple_secure_storage.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

/// Owns the notebook shared by the mobile screens.
final workspaceProvider = ChangeNotifierProvider<Workspace>(
  (ref) => Workspace(),
);

/// Owns the open notebook: its storage, its session and its synchronization with the server.
///
/// The reminders, the phone calendar copy and the PRONOTE journal state are separate notifiers,
/// each with its own provider, which the workspace keeps up to date after every change.
class Workspace extends ChangeNotifier {
  /// Creates the workspace, using [api] or a new HTTP client, and [reminders] or the phone notifications.
  Workspace({AgendaApi? api, ReminderScheduler? reminders}) : api = api ?? AgendaApi(client: http.Client()), reminders = reminders ?? ReminderScheduler();

  /// Client used to communicate with the selected server.
  final AgendaApi api;

  /// Scheduler of the reminders stored on this device.
  final ReminderScheduler reminders;

  /// State of the PRONOTE journal of the open notebook.
  final JournalStatus journal = JournalStatus();

  /// Account-scoped SQLite cache initialized on startup.
  late AgendaStore store;

  /// The phone calendar is shared by this install, with separate opt-ins per notebook.
  late final DeviceCalendar deviceCalendar = DeviceCalendar(store: store);

  /// Copies of the notebooks to the phone calendar.
  late final DeviceCalendarSync calendarSync = DeviceCalendarSync(calendar: deviceCalendar);

  /// Whether local storage is open.
  bool ready = false;

  /// Whether a synchronization is running.
  bool syncing = false;

  /// Why the local notebook could not be opened at startup.
  String? initError;

  /// Outcome of the last synchronization, when it failed.
  String? notice;

  /// Only a rejection of the notebook credentials calls for a new sign-in.
  bool sessionExpired = false;

  /// Last content explicitly copied within this session.
  final EventClipboard eventClipboard = EventClipboard();

  /// Current notebook account, or null before one is opened.
  Session? session;

  /// Planned synchronization, replaced when another change comes in.
  Timer? _saveTimer;

  /// Whether an edit was made while a synchronization was running.
  bool _editedDuringSync = false;

  /// Current scope's entries, excluding calendar rows explicitly marked as out of scope.
  List<Entry> get entries => session == null ? [] : applyLessonVisibility(store.list(session!.scope).where((e) => e.data['sourceCalendarKind'] != 'excluded').toList());

  /// Queues a visibility change even when offline. Re-enabling a rule reuses its tombstone.
  void setLessonTypeHidden(Entry lesson, {required bool hidden}) {
    final String id = visibilityRuleId(lesson.data);
    final Entry? previous = store.get(session!.scope, id);
    if ((previous != null && !previous.deleted) == hidden) {
      return;
    }
    save(id, {'kind': 'lessonVisibility', 'title': lesson.title, 'visibilitySchool': visibilitySchool(lesson.data)}, before: previous, deleted: !hidden);
  }

  /// Address proposed at sign-in, including the host of a pre-settings session.
  String get preferredInstance {
    final Session? active = session;
    return store.preferredInstance ?? (active != null && !active.local ? active.origin : defaultInstance);
  }

  /// Change the next sign-in destination without moving credentials or cached items.
  void setPreferredInstance(String value) {
    store.setPreferredInstance(normalizeOrigin(value));
    notifyListeners();
  }

  /// Number of local changes awaiting acknowledgment.
  int get pending => session == null ? 0 : store.pendingCount(session!.scope);

  /// Open SQLite, restore the device session and resume reminders and synchronization.
  Future<void> initialize() async {
    initError = null;
    try {
      await SimpleSecureStorage.initialize(
        const InitializationOptions(
          appName: 'Café Latte',
          namespace: 'fr.cafelatte',
        ),
      );
      final Directory dir = await getApplicationSupportDirectory();
      store = AgendaStore(db: sqlite3.open('${dir.path}/agenda.sqlite3'));
      final String? saved = await SimpleSecureStorage.read('session');
      if (saved != null) {
        session = Session.fromJson(jsonDecode(saved) as Json);
      }
      ready = true;
      await refreshDeviceAgenda();
      _requestSync();
    } catch (_) {
      initError = translations.notebook.localFailed;
    }
    notifyListeners();
  }

  /// Persist a new session and switch to the corresponding notebook.
  Future<void> open(Session next) async {
    if (next.accountId case final String id) {
      final String? previous = store.accountId(next.scope);
      if (previous != null && previous != id) {
        await _eraseCache(next);
      }
      store.bindAccount(next.scope, id);
    }
    await SimpleSecureStorage.write('session', jsonEncode(next.toJson()));
    eventClipboard.clear();
    session = next;
    journal.clear();
    sessionExpired = false;
    notice = null;
    notifyListeners();
    await refreshDeviceAgenda();
    _requestSync();
  }

  /// Sign out of the current instance and clear the stored session.
  Future<void> close() async {
    if (syncing) {
      return;
    }
    _saveTimer?.cancel();
    final Session active = session!;
    if (!active.local && store.preferredInstance == null) {
      store.setPreferredInstance(active.origin);
    }
    if (!active.local) {
      try {
        await api.call(
          active.origin,
          'auth/logout',
          method: 'POST',
          body: {},
          token: active.token,
        );
      } on ApiException catch (e) {
        if (e.status != 401) {
          rethrow;
        }
      }
    }
    await _forgetSession();
  }

  /// Delete the selected notebook, including locally queued edits and cached files.
  Future<void> eraseNotebook(Session owner) async {
    if (session != owner || syncing) {
      throw StateError(translations.common.notebookChanged);
    }
    _saveTimer?.cancel();
    syncing = true;
    notifyListeners();
    try {
      if (!owner.local) {
        try {
          await api.call(owner.origin, 'auth/account', method: 'DELETE', token: owner.token, body: {'confirmEmail': owner.email});
        } on ApiException catch (error) {
          if (!error.accountDeleted) {
            rethrow;
          }
        }
      }
      await _finishErasure(owner);
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<bool> _eraseCache(Session owner) async {
    final bool calendarCleared = await calendarSync.erase(owner.scope);
    await SimpleSecureStorage.delete('portal-${owner.scope}');
    store.eraseNotebook(owner.scope);
    return calendarCleared;
  }

  Future<void> _finishErasure(Session owner) async {
    final bool calendarCleared = await _eraseCache(owner);
    await _forgetSession();
    notice = calendarCleared ? translations.account.erased : translations.account.calendarRemaining;
    notifyListeners();
  }

  Future<void> _forgetSession() async {
    await SimpleSecureStorage.delete('session');
    eventClipboard.clear();
    session = null;
    journal.clear();
    sessionExpired = false;
    notice = null;
    await refreshDeviceAgenda();
    notifyListeners();
  }

  /// Reads already started by a preview or editor in this session.
  final Map<(Session, String), Future<Json>> _lessonReads = {};

  /// Share an in-flight read when the teacher opens a lesson already loading on the board.
  Future<Json> readLesson(Session owner, String id) {
    final (Session, String) key = (owner, id);
    return _lessonReads.putIfAbsent(
      key,
      () => _readLesson(owner, id).whenComplete(() {
        _lessonReads.remove(key);
      }),
    );
  }

  /// Update just this lesson while preserving any edits made during the request.
  Future<Json> _readLesson(Session owner, String id) async {
    final Json result = await api.call(
      owner.origin,
      'integrations/teacher',
      method: 'POST',
      token: owner.token,
      body: {
        'action': 'read',
        'itemId': id,
        'preferCalendar': true,
      },
    );
    if (session != owner) {
      throw StateError(translations.common.notebookChanged);
    }
    final dynamic updated = result['item'];
    if (updated is Json && updated['id'] == id) {
      store.receive(owner.scope, updated);
      notifyListeners();
    }
    return result;
  }

  /// Check the payload limits shared by single changes and series.
  void _validateEntry(Json data) {
    if ((data['title'] as String).length > 300) {
      throw FormatException(translations.notebook.titleTooLong);
    }
    for (final key in ['group', 'location', 'content', 'homework']) {
      if ((data[key] as String? ?? '').length > 32000) {
        throw FormatException(translations.notebook.fieldTooLong);
      }
    }
    if ((data['todos'] as List? ?? []).length > 300) {
      throw FormatException(
        translations.notebook.tooManyTasks,
      );
    }
    final String json = jsonEncode(data);
    if (json.length > 65000 || utf8.encode(json).length > 95000) {
      throw FormatException(translations.notebook.entryTooLarge);
    }
  }

  /// Queue all occurrences together and refresh the device agenda just once.
  void createSeries(Map<String, Json> occurrences) {
    occurrences.values.forEach(_validateEntry);
    store.createSeries(session!.scope, occurrences);
    _afterEdit();
  }

  /// Validate and queue a notebook change against the version seen by the editor.
  void save(String id, Json data, {Entry? before, bool deleted = false}) {
    _validateEntry(data);
    store.edit(
      session!.scope,
      id,
      data,
      expectedGeneration: before?.generation,
      deleted: deleted,
    );
    _afterEdit();
  }

  /// Check one private task on the latest local copy, preserving edits queued while offline.
  void setPreparationDone(String itemId, String todoId, {required bool done}) {
    final Entry? entry = store.get(session!.scope, itemId);
    final List<Json> todos = (entry?.data['todos'] as List<dynamic>? ?? []).whereType<Json>().toList();
    final int index = todos.indexWhere((todo) => todo['id'] == todoId);
    if (entry == null || entry.deleted || index < 0) {
      throw FormatException(translations.notebook.itemUnavailable);
    }
    if (todos[index]['done'] == done) {
      return;
    }
    todos[index] = {...todos[index], 'done': done};
    save(itemId, {...entry.data, 'todos': todos}, before: entry);
  }

  /// Bring back an entry deleted on this device, as long as it is still known locally.
  void undoRemove(String id) {
    final Entry? entry = store.get(session!.scope, id);
    if (entry == null || !entry.deleted) {
      throw FormatException(translations.notebook.itemUnavailable);
    }
    save(id, entry.data, before: entry);
  }

  /// Whether this notebook has offline edits from before the annual reset.
  bool get hasAnnualCopies => session != null && store.hasAnnualCopies(session!.scope);

  /// Delete one reviewed local copy without scheduling an upload.
  void discardAnnualCopy(Entry copy, Session active) {
    if (active == session) {
      store.discardAnnualCopy(active.scope, copy);
      notifyListeners();
    }
  }

  /// Snapshot the current device notebook, fetching uncached account files on demand.
  Future<Uint8List> exportNotebook([List<Entry>? selection]) async {
    final Session active = session!;
    final Uint8List bytes = await NotebookArchive.export(selection ?? entries, (id) async {
      final Uint8List? cached = store.fileBytes(active.scope, id);
      if (cached != null) {
        return cached;
      }
      if (active.local || active != session) {
        throw FormatException(
          translations.notebook.attachmentUnavailable,
        );
      }
      final Json result = await api.call(
        active.origin,
        'files/$id',
        token: active.token,
      );
      return base64Decode(result['bytes'] as String);
    });
    if (active != session) {
      throw FormatException(translations.common.notebookChanged);
    }
    return bytes;
  }

  /// Merge a validated archive, then update reminders and the ordinary offline queue.
  int restoreNotebook(NotebookArchive archive, Session active) {
    if (active != session) {
      throw FormatException(translations.common.notebookChanged);
    }
    final int count = archive.restore(store, active.scope);
    if (count > 0) {
      _afterEdit();
    }
    return count;
  }

  /// Refreshes the phone views and plans a synchronization after a local change.
  void _afterEdit() {
    notifyListeners();
    runInBackground(refreshDeviceAgenda, name: 'device-agenda');
    if (!session!.local) {
      if (syncing) {
        _editedDuringSync = true;
      } else {
        _requestSync(delay: const Duration(milliseconds: 700));
      }
    }
  }

  /// Plans a synchronization, replacing any one already planned, so that edits made in a row are sent together.
  void _requestSync({Duration delay = Duration.zero}) {
    _saveTimer?.cancel();
    _saveTimer = Timer(delay, () => runInBackground(sync, name: 'sync'));
  }

  /// Update both phone views after local edits, remote changes or reopening the app.
  Future<void> refreshDeviceAgenda() async {
    await Future.wait([
      reminders.refresh(session?.scope ?? '', entries),
      calendarSync.refresh(session?.scope),
    ]);
  }

  /// Synchronize local edits and optionally fetch a fresh school timetable.
  Future<void> sync({bool refreshCourses = false}) async {
    final Session? active = session;
    if (syncing || active == null || active.local) {
      return;
    }
    _saveTimer?.cancel();
    _editedDuringSync = false;
    syncing = true;
    notifyListeners();
    try {
      await api.sync(store, active);
      if (session != active) {
        return;
      }
      store.recordSync(active.scope);
      sessionExpired = false;
      notice = null;
      notifyListeners();
      try {
        if (refreshCourses) {
          final Json feed = await api.call(
            active.origin,
            'integrations/pronote',
            token: active.token,
          );
          if (feed['connected'] == true) {
            await api.call(
              active.origin,
              'integrations/pronote/refresh',
              method: 'POST',
              token: active.token,
              body: {
                'force': true,
              },
            );
            await api.pull(store, active);
          }
        }
        final (:List<JournalConflict> conflicts, :String? version) = await api.syncJournal(store, active);
        if (session == active) {
          journal.report(conflicts, version: version);
        }
      } catch (_) {
        if (session == active) {
          journal.fail(translations.notebook.pronoteUnavailable);
        }
      }
    } on ApiException catch (e) {
      if (session != active) {
        return;
      }
      if (e.accountDeleted) {
        await _finishErasure(active);
      } else {
        sessionExpired = e.status == 401 && e.reconnectPortal == null;
        notice = e.message;
      }
    } catch (_) {
      if (session != active) {
        return;
      }
      sessionExpired = false;
      notice = translations.notebook.syncUnavailable;
      // Unsent edits leave on their own once the network is back, without reopening the app.
      if (entries.any((entry) => entry.dirty)) {
        _requestSync(delay: const Duration(seconds: 30));
      }
    } finally {
      syncing = false;
      notifyListeners();
      await refreshDeviceAgenda();
      if (_editedDuringSync && notice == null) {
        _requestSync();
      }
    }
  }

  /// Send the selected journal version to the instance and reload the result.
  Future<void> resolveJournal(
    JournalConflict conflict, {
    required bool useRemote,
  }) => _resolveJournals(
    [conflict],
    (active) => api.chooseJournal(active, conflict, useRemote: useRemote),
  );

  /// Reject a confirmation if another sync has already replaced the displayed list.
  Future<void> resolveAllJournals(String version, {required bool useRemote}) async {
    if (version != journal.version || journal.conflicts.length < 2) {
      throw StateError(translations.journal.listChanged);
    }
    await _resolveJournals(
      journal.conflicts,
      (active) => api.chooseAllJournals(active, version, useRemote: useRemote),
    );
  }

  /// Protect unsent phone edits and refresh the notebook once for the entire choice.
  Future<void> _resolveJournals(
    List<JournalConflict> conflicts,
    Future<void> Function(Session) submit,
  ) async {
    final Session? active = session;
    if (syncing || active == null || active.local) {
      throw StateError(translations.notebook.syncBeforeChoosing);
    }
    for (final JournalConflict conflict in conflicts) {
      final Entry? entry = store.get(active.scope, conflict.itemId);
      if (entry?.dirty == true || entry?.conflict != null) {
        throw StateError(translations.notebook.syncBeforeChoosing);
      }
    }
    syncing = true;
    notifyListeners();
    try {
      await submit(active);
    } on ApiException catch (e) {
      if (e.status == 409) {
        throw StateError(
          conflicts.length > 1 ? translations.journal.listChanged : translations.notebook.lessonChanged,
        );
      }
      rethrow;
    } finally {
      syncing = false;
      await sync();
    }
  }

  /// Resolve a local synchronization conflict against the cached server revision.
  void resolve(Entry entry, bool useLocal) {
    store.resolve(session!.scope, entry, useLocal: useLocal);
    notifyListeners();
    runInBackground(refreshDeviceAgenda, name: 'device-agenda');
    _requestSync();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    eventClipboard.dispose();
    super.dispose();
  }
}
