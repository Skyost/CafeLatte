import 'dart:convert';
import 'dart:io';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/editor/domain/repeat.dart';
import 'package:cafe_latte/features/holidays/data/school_holidays.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_visibility.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/search/domain/notebook_search.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../../support/silent_reminders.dart';

Entry entry(String id, Json data) => Entry(id: id, data: data, revision: 1, dirty: false, deleted: false, generation: 1, conflict: null);

class LocalWorkspace extends Workspace {
  LocalWorkspace()
    : super(
        api: AgendaApi(client: MockClient((_) async => http.Response('', 500))),
        reminders: SilentReminderScheduler(),
      ) {
    session = const Session.local();
    store = AgendaStore(db: sqlite3.openInMemory());
  }
}

void main() {
  test('les vacances commencent au départ et se terminent à la reprise, comme sur le web', () {
    final Json sample = jsonDecode(File('../packages/shared/fixtures/school-holidays.json').readAsStringSync()) as Json;
    final List<SchoolHoliday> holidays = readHolidays(sample['records']);
    for (final Json instant in (sample['instants'] as List<dynamic>).cast<Json>()) {
      check(holidayAt(DateTime.parse(instant['at'] as String), holidays) != null).equals(instant['inHoliday'] as bool);
    }
  });

  test('une règle reçue du web couvre les prochaines séances et se retire hors ligne', () {
    final LocalWorkspace w = LocalWorkspace();
    final String scope = w.session!.scope;
    const String portal = 'https://ecole.example/pronote/professeur.html';
    const String id = '5c6f0453-c970-8a60-b451-65a7fbcfc7b7';
    final Json lesson = {'kind': 'lesson', 'title': 'Collège Létot - Bayeux', 'schoolPortal': portal};
    check(visibilityRuleId(lesson)).equals(id);
    w.store.receive(scope, {
      'id': id,
      'revision': 1,
      'deleted': false,
      'data': {'kind': 'lessonVisibility', 'title': lesson['title'], 'visibilitySchool': portal},
    });
    for (final (key, data) in [
      ('future', {...lesson, 'title': 'COLLÈGE   LÉTOT - BAYEUX'}),
      ('individual', {...lesson, 'hidden': true}),
      ('elsewhere', {...lesson, 'schoolPortal': 'https://autre.example/pronote/professeur.html'}),
      ('meeting', {...lesson, 'kind': 'meeting'}),
    ]) {
      w.store.receive(scope, {'id': key, 'revision': 1, 'deleted': false, 'data': data});
    }
    check(w.entries.where((e) => e.hidden).map((e) => e.id)).deepEquals(['future', 'individual']);
    final Entry future = w.entries.firstWhere((e) => e.id == 'future');
    w.setLessonTypeHidden(future, hidden: false);
    check(w.store.get(scope, id)!.dirty).isTrue;
    check(w.store.get(scope, id)!.deleted).isTrue;
    check(w.entries.where((e) => e.hidden).single.id).equals('individual');
    check(w.store.get(scope, 'future')!.dirty).isFalse;
    w.setLessonTypeHidden(future, hidden: true);
    check(w.store.get(scope, id)!.deleted).isFalse;
    check(w.entries.firstWhere((e) => e.id == 'future').hidden).isTrue;
  });

  test('la recherche ignore accents, majuscules et exposants', () {
    final List<Entry> entries = [
      entry('a', {
        'kind': 'lesson',
        'title': 'Mathématiques',
        'group': '5ᵉ B',
        'start': '2026-11-26T08:00:00Z',
      }),
      entry('b', {
        'kind': 'note',
        'title': 'Idées',
        'content': 'Préparer la séance sur les fractions',
      }),
    ];
    check(searchNotebook(entries, '5e b').map((r) => r.entry.id)).isA<Iterable<dynamic>>().deepEquals(['a']);
    final List<SearchResult> note = searchNotebook(entries, 'SEANCE');
    check(note.single.entry.id).equals('b');
    check(note.single.excerpt).isNotNull().contains('séance');
    check(searchNotebook(entries, '')).isEmpty;
  });

  test('la recherche retrouve les devoirs structurés et les noms de documents du cours et des devoirs', () {
    final Entry lesson = entry('a', {
      'kind': 'lesson',
      'title': 'Mathématiques',
      'content': 'Exercices page 58',
      'attachments': [
        {'label': 'Plan.pdf'},
      ],
      'additionalContents': [
        {
          'attachments': [
            {'label': 'Corrigé.pdf'},
          ],
        },
      ],
      'assignments': [
        {
          'text': 'Compléter le tableau page 59',
          'attachments': [
            {'label': 'Exercices.pdf'},
          ],
        },
      ],
    });
    check(searchNotebook([lesson], 'math page 59').single.excerpt).equals('Compléter le tableau page 59');
    for (final String phrase in ['completer le tableau', 'plan.pdf', 'corrige.pdf', 'exercices.pdf']) {
      final SearchResult match = searchNotebook([lesson], 'math $phrase').single;
      check(match.entry).equals(lesson);
      check(fold(match.excerpt!)).contains(phrase);
    }
  });

  test('la répétition garde l’heure, saute les vacances et s’arrête à la date choisie', () {
    final first = DateTime(2026, 12, 10, 8);
    final List<SchoolHoliday> holidays = readHolidays([
      {
        'description': 'Vacances de Noël',
        'start_date': '2026-12-18T23:00:00+00:00',
        'end_date': '2027-01-03T23:00:00+00:00',
        'population': '-',
      },
      {
        'description': 'Vacances de Noël',
        'start_date': '2026-12-18T23:00:00+00:00',
        'end_date': '2027-01-03T23:00:00+00:00',
        'population': 'Enseignants',
      },
    ]);
    check(holidays).length.equals(1);
    final List<DateTime> all = repeatedStarts(first, 1, DateTime(2027, 1, 14));
    check(all.map((d) => d.day)).isA<Iterable<dynamic>>().deepEquals([17, 24, 31, 7, 14]);
    check(all.every((d) => d.hour == 8)).isTrue;
    final List<DateTime> skipped = repeatedStarts(
      first,
      1,
      DateTime(2027, 1, 14),
      skip: (d) => holidayAt(d, holidays) != null,
    );
    check(skipped.map((d) => d.day)).isA<Iterable<dynamic>>().deepEquals([17, 7, 14]);
  });

  test(
    'une copie garde le contenu mais pas les liens avec l’établissement',
    () {
      final Json copy = copyOfEntry({
        'kind': 'council',
        'title': 'Conseil',
        'schoolId': 'école',
        'todos': [
          {'id': '1', 'text': 'Bulletins', 'done': true},
        ],
      });
      check(copy['kind']).equals('meeting');
      check(copy.containsKey('schoolId')).isFalse;
      check((copy['todos'] as List).single['done']).equals(false);
    },
  );

  test('une fiche supprimée revient avec son contenu', () {
    final w = LocalWorkspace();
    w.save('note', {'kind': 'note', 'title': 'Code de la salle'});
    final Entry saved = w.store.get(w.session!.scope, 'note')!;
    w.save('note', saved.data, before: saved, deleted: true);
    check(w.entries.where((e) => !e.deleted)).isEmpty;
    w.undoRemove('note');
    check(w.entries.where((e) => !e.deleted).single.title).equals('Code de la salle');
    check(() => w.undoRemove('note')).throws<FormatException>();
  });
}
