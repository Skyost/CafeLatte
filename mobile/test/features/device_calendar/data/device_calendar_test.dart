import 'dart:ui' show Color;

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/features/device_calendar/data/device_calendar.dart';
import 'package:cafe_latte/features/device_calendar/presentation/device_calendar_setting.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:checks/checks.dart';
import 'package:eventide/eventide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../../support/finder_checks.dart';

class Phone extends Eventide {
  static const destination = ETCalendar(
    id: 'phone',
    title: 'Café Latte',
    color: Color(0xff000000),
    isWritable: true,
    account: ETAccount(id: 'local', name: 'local', type: 'local'),
  );
  bool exists = false;
  bool deny = false;
  bool interruptCreation = false;
  int reads = 0;
  int creates = 0;
  int updates = 0;
  final events = <String, ETEvent>{};

  @override
  Future<Iterable<ETCalendar>> retrieveCalendars({
    bool onlyWritableCalendars = true,
    ETAccount? account,
  }) async {
    reads++;
    if (deny) {
      throw const ETPermissionException(message: 'Denied');
    }
    return [if (exists) destination];
  }

  @override
  Future<ETCalendar> createCalendar({
    required String title,
    required Color color,
    ETAccount? account,
  }) async {
    exists = true;
    return destination;
  }

  @override
  Future<ETEvent> createEvent({
    required String calendarId,
    required String title,
    required DateTime startDate,
    required DateTime endDate,
    bool isAllDay = false,
    String? description,
    String? url,
    String? location,
    Iterable<Duration>? reminders,
    String? recurrenceRule,
  }) async {
    final id = (++creates).toString();
    final ETEvent event = events[id] = ETEvent(
      id: id,
      calendarId: calendarId,
      title: title,
      startDate: startDate,
      endDate: endDate,
      isAllDay: isAllDay,
      description: description,
      location: location,
    );
    if (interruptCreation) {
      interruptCreation = false;
      throw StateError('Simulated interruption after native insertion');
    }
    return event;
  }

  @override
  Future<Iterable<ETEvent>> retrieveEvents({
    required String calendarId,
    DateTime? startDate,
    DateTime? endDate,
  }) async => events.values.where(
    (e) => e.calendarId == calendarId && !e.startDate.isBefore(startDate!) && !e.endDate.isAfter(endDate!),
  );

  @override
  Future<ETEvent> updateEvent(
    ETEvent event, {
    String? calendarId,
    String? title,
    DateTime? startDate,
    DateTime? endDate,
    bool? isAllDay,
    String? description,
    String? url,
    String? location,
    Iterable<Duration>? reminders,
    String? recurrenceRule,
    ETSpan span = ETSpan.thisEvent,
    DateTime? originalInstanceDate,
  }) async {
    if (!events.containsKey(event.id)) {
      throw const ETNotFoundException(message: 'Missing');
    }
    updates++;
    return events[event.id] = event;
  }

  @override
  Future<void> deleteEvent({
    required String eventId,
    ETSpan span = ETSpan.thisEvent,
    DateTime? originalInstanceDate,
  }) async {
    if (events.remove(eventId) == null) {
      throw const ETNotFoundException(message: 'Missing');
    }
  }
}

class _CalendarWorkspace extends Workspace {
  _CalendarWorkspace(AgendaStore notebook, this.calendar) {
    store = notebook;
    session = const Session.local();
  }

  final DeviceCalendar calendar;

  @override
  DeviceCalendar get deviceCalendar => calendar;
}

void main() {
  late AgendaStore store;
  late Phone phone;
  late DeviceCalendar calendar;
  const scope = 'local';
  const date = '2026-11-30T12:00:00Z';
  void put(
    String id,
    String kind, {
    String book = scope,
    bool deleted = false,
    Json? fields,
  }) {
    final Entry? previous = store.get(book, id);
    store.edit(
      book,
      id,
      {
        'kind': kind,
        'title': id,
        'start': date,
        'content': 'private lesson text',
        ...?fields,
      },
      expectedGeneration: previous?.generation,
      deleted: deleted,
    );
  }

  setUp(() {
    store = AgendaStore(db: sqlite3.openInMemory());
    phone = Phone();
    calendar = DeviceCalendar(store: store, native: phone);
    addTearDown(store.db.close);
  });

  test('exports dated selections, keeps IDs on changes and removes only owned copies', () async {
    for (final String kind in timedKinds) {
      put(kind, kind);
    }
    put('no date', 'task', fields: {'start': null});
    put('hidden', 'lesson', fields: {'hidden': true});
    put('excluded', 'lesson', fields: {'sourceCalendarKind': 'excluded'});
    put('undated note', 'note');
    await calendar.sync(scope);
    check(phone.reads).equals(0);
    calendar.setSelection(scope, {'lesson'});
    await calendar.sync(scope);
    final String id = phone.events.keys.single;
    check(phone.events[id]!.title).equals('lesson');
    check(phone.events[id]!.description).isNotNull().not(Condition.it<String>()..contains('private lesson text'));
    calendar.setSelection(scope, {'lesson', 'meeting'});
    await calendar.sync(scope);
    check(phone.events.length).equals(2);
    calendar.setSelection(scope, calendarTypes.keys.toSet());
    await calendar.sync(scope);
    check(phone.events.length).equals(4);
    check(phone.updates).equals(0);
    put(
      'lesson',
      'lesson',
      fields: {
        'sourceStatus': 'cancelled',
        'start': '2026-12-01T08:00:00Z',
        'location': '203',
        'group': '4D',
      },
    );
    await calendar.sync(scope);
    check(phone.events[id]!.title).equals('Cours annulé · lesson');
    check(phone.events[id]!.startDate.toUtc()).equals(DateTime.utc(2026, 12, 1, 8));
    check(phone.events[id]!.description).isNotNull().startsWith('4D\n');
    check(phone.events[id]!.location).equals('203');
    check(phone.updates).equals(1);
    put('meeting', 'meeting', deleted: true);
    put('council', 'council', fields: {'hidden': true});
    await calendar.sync(scope);
    check(phone.events.length).equals(2);
    final ETEvent manual = await phone.createEvent(
      calendarId: 'phone',
      title: 'Dentiste',
      startDate: DateTime.utc(2026),
      endDate: DateTime.utc(2026, 1, 2),
    );
    final reopened = DeviceCalendar(store: store, native: phone);
    check(reopened.selection(scope)).deepEquals(timedKinds);
    reopened.setSelection(scope, {});
    await reopened.sync(scope);
    check(phone.events.keys).isA<Iterable<dynamic>>().deepEquals([manual.id]);
  });

  test('keeps independent opt-ins and native copies for notebooks with identical item IDs', () async {
    put('maths', 'lesson');
    put('maths', 'lesson', book: 'other');
    calendar.setSelection(scope, {'lesson'});
    await calendar.sync(scope);
    await calendar.sync('other');
    check(phone.events.length).equals(1);
    calendar.setSelection('other', {'lesson'});
    await calendar.sync('other');
    check(phone.events.length).equals(2);
    final ETEvent other = phone.events.values.last;
    calendar.setSelection(scope, {});
    await calendar.sync(scope);
    check(phone.events.values.single).equals(other);
  });

  test('recovers a native creation after interruption, even if the entry has moved', () async {
    put('course', 'lesson');
    calendar.setSelection(scope, {'lesson'});
    phone.interruptCreation = true;
    await calendar.sync(scope);
    check(calendar.warning(scope)).isNotNull();
    final ETEvent first = phone.events.values.single;
    put('course', 'lesson', fields: {'start': '2027-01-02T12:00:00Z'});
    final reopened = DeviceCalendar(store: store, native: phone);
    await reopened.sync(scope, retry: true);
    check(reopened.warning(scope)).isNull;
    check(phone.creates).equals(1);
    check(phone.events.values.single.id).equals(first.id);
    check(phone.events.values.single.startDate.toUtc()).equals(DateTime.utc(2027, 1, 2, 12));
    phone.events.clear();
    await reopened.sync(scope, retry: true);
    check(phone.events.values.single.title).equals('course');
  });

  test('retains pending removals and does not prompt again after permission denial', () async {
    put('meeting', 'meeting');
    calendar.setSelection(scope, {'meeting'});
    await calendar.sync(scope);
    phone.deny = true;
    calendar.setSelection(scope, {});
    await calendar.sync(scope);
    check(calendar.warning(scope)).isNotNull().contains('Autorisez');
    final int attempts = phone.reads;
    await calendar.sync(scope);
    check(phone.reads).equals(attempts);
    phone.deny = false;
    await calendar.sync(scope, retry: true);
    check(phone.events).isEmpty;
    check(calendar.needsSync(scope)).isFalse;
  });
  test(
    'keeps ownership when the calendar account temporarily disappears',
    () async {
      put('maths', 'lesson');
      calendar.setSelection(scope, {'lesson'});
      await calendar.sync(scope);
      final String id = phone.events.keys.single;
      phone.exists = false;
      await calendar.sync(scope);
      check(calendar.warning(scope)).isNotNull().contains('introuvable');
      phone.exists = true;
      await calendar.sync(scope, retry: true);
      check(phone.events.keys).isA<Iterable<dynamic>>().deepEquals([id]);
    },
  );

  testWidgets('le réglage permet de choisir un type, tous les types ou aucun', (
    tester,
  ) async {
    final workspace = _CalendarWorkspace(store, calendar);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [workspaceProvider.overrideWith((_) => workspace)],
        child: MaterialApp(
          builder: (context, child) => LatteFrame(child: child),
          home: const Scaffold(body: DeviceCalendarSetting()),
        ),
      ),
    );
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Choisir les types');
    await tap('Conseils de classe');
    await tap('Annuler');
    check(phone.reads).equals(0);
    await tap('Choisir les types');
    await tap('Conseils de classe');
    await tap('Appliquer');
    check(calendar.selection(scope)).deepEquals({'council'});
    await tap('Choisir les types');
    await tap('Tous les types');
    check(tester.widgetList<FCheckbox>(find.byType(FCheckbox)).every((c) => c.value)).isTrue;
    await tap('Appliquer');
    check(calendar.selection(scope)).deepEquals(timedKinds);
    await tap('Choisir les types');
    await tap('Tous les types');
    await tap('Appliquer');
    check(find.text('Désactivé')).findsOne();
  });
}
