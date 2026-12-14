import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/board/domain/lesson_homework.dart';
import 'package:cafe_latte/features/board/presentation/board_analog_clock.dart';
import 'package:cafe_latte/features/board/presentation/board_canvas.dart';
import 'package:cafe_latte/features/board/presentation/board_page.dart';
import 'package:cafe_latte/features/editor/presentation/entry_editor.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_parts.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

import '../../support/local_app.dart';

/// Builds a notebook entry for the tests.
Entry entry(String id, Json data) => Entry(id: id, data: data, revision: 1, dirty: false, deleted: false, generation: 1, conflict: null);

void main() {
  setUpAll(prepareLocalApp);

  test('les durées de départ acceptent les secondes et conservent les anciens minuteurs', () {
    check(timerSeconds(BoardModule({}))).equals(300);
    check(timerSeconds(BoardModule({'minutes': 6}))).equals(360);
    check(formatTimer(timerSeconds(BoardModule({'minutes': 0, 'seconds': 7})))).equals('0:07');
    check(validTimerDuration(0, 0)).isFalse;
    check(validTimerDuration(0, 1)).isTrue;
    check(validTimerDuration(0, 60)).isFalse;
    check(validTimerDuration(240, 0)).isTrue;
    check(validTimerDuration(240, 1)).isFalse;
  });

  test('les groupes sont équilibrés et suivent la liste comme sur le web', () {
    const roster = 'Ada\nBen\nCléo\nDan\nEva\nFlo\nGus';
    final List<List<String>> byCount = formGroups(BoardModule({'text': roster, 'groupBy': 'count', 'groupValue': 3}), Random(1));
    check(byCount.map((group) => group.length)).deepEquals([3, 2, 2]);
    check(byCount.expand((group) => group).toSet()).deepEquals(roster.split('\n').toSet());
    check(formGroups(BoardModule({'text': roster, 'groupBy': 'size', 'groupValue': 2})).map((group) => group.length)).deepEquals([2, 2, 2, 1]);
    check(
      currentGroups(
        BoardModule({
          'text': 'ada\nBen',
          'groups': [
            ['Ada', 'Cléo'],
            ['Dan'],
          ],
        }),
      ),
    ).deepEquals([
      ['ada'],
    ]);
    final ({List<String> steps, int current}) plan = stepList(BoardModule({'text': 'Lire\n\nChercher ', 'step': 9}));
    check(plan.steps).deepEquals(['Lire', 'Chercher']);
    check(plan.current).equals(1);
  });

  test('le compte à rebours et la séance du jour suivent le calendrier local', () {
    final now = DateTime(2026, 11, 30, 10, 30);
    check(parseDay('2026-02-30')).isNull;
    check(formatDay(parseDay('2026-12-01')!)).equals('2026-12-01');
    check(daysUntil(DateTime(2026, 12, 1), now)).equals(1);
    check(daysUntil(DateTime(2026, 11, 20), now)).equals(-10);
    Entry lesson(String id, int hour, [Json extra = const {}]) => entry(id, {
      'kind': 'lesson',
      'title': id,
      'start': DateTime(2026, 11, 30, hour).toIso8601String(),
      'end': DateTime(2026, 11, 30, hour + 1).toIso8601String(),
      ...extra,
    });
    final List<Entry> entries = [
      lesson('fini', 8),
      lesson('annulé', 10, {'sourceStatus': 'cancelled'}),
      lesson('en cours', 10),
      lesson('ensuite', 14),
    ];
    check(lessonOfDay(entries, now)?.entry.id).equals('en cours');
    check(lessonOfDay(entries, DateTime(2026, 11, 30, 12))?.current).equals(false);
    check(lessonOfDay(entries, DateTime(2026, 11, 30, 16))).isNull;
  });

  test('le travail attendu recoupe les échéances et le calendrier sans mélanger les classes', () {
    final Entry lesson = entry('actuelle', {
      'kind': 'lesson',
      'start': '2027-01-04T10:00:00',
      'group': '4D',
      'schoolId': 'college',
      'teacherSubject': 'maths',
      'sourceDescription':
          '<strong>Donné le 18/12 :</strong><div>Réviser les carrés.</div>Carrés.pdf\nAccompagnants : ne pas projeter\n'
          '<strong>Donné le 17/12 :</strong><p>Apporter l’équerre.</p>\n<strong>Pour le 06/01 :</strong><p>Nouveau devoir.</p>',
    });
    Entry previous(String id, [Json changes = const {}]) => entry(id, {
      'kind': 'lesson',
      'start': '2026-12-18T10:00:00',
      'group': '4d',
      'schoolId': 'college',
      'teacherSubject': 'maths',
      'assignments': [
        {
          'text': 'Réviser les carrés.',
          'due': '04/01',
          'attachments': [
            {'label': 'Carrés.pdf'},
          ],
        },
        {'text': 'Tracer un triangle.', 'due': '2027-01-04'},
        {'text': 'Exercice 2.', 'due': '05/01/2027'},
      ],
      ...changes,
    });
    final List<Assignment> expected = homeworkForLesson(lesson, [
      previous('origine'),
      previous('autre classe', {'group': '5D'}),
      previous('autre école', {'schoolId': 'lycée'}),
      previous('autre matière', {'teacherSubject': 'français'}),
      previous('annulée', {'sourceStatus': 'cancelled'}),
    ]);
    check(expected.map((task) => task.text).toList()).deepEquals(['Réviser les carrés.', 'Apporter l’équerre.', 'Tracer un triangle.']);
    check(expected.first.attachments.single.label).equals('Carrés.pdf');
  });

  testWidgets('la projection conserve la mise en forme et les deux volets de travail sont indépendants', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final LocalTestWorkspace workspace = LocalTestWorkspace();
    final String scope = workspace.session!.scope;
    final DateTime start = DateTime.now().subtract(const Duration(minutes: 5));
    workspace.store
      ..edit(scope, 'lesson', {
        'kind': 'lesson',
        'title': 'Triangles',
        'lessonTitle': 'Construction au compas',
        'start': start.toIso8601String(),
        'content': 'Tracer une hauteur.',
        'contentOps': [
          {
            'insert': 'Tracer',
            'attributes': {'bold': true},
          },
          {'insert': ' une '},
          {
            'insert': 'hauteur',
            'attributes': {'underline': true},
          },
          {'insert': '.\n'},
        ],
        'sourceDescription': '<strong>Donné le 01/12 :</strong><p>Apporter le compas.</p>',
        'assignments': [
          {'text': 'Exercice 2', 'due': '2026-12-16'},
        ],
      }, expectedGeneration: null)
      ..edit(scope, 'board', {
        'kind': 'board',
        'title': 'Géométrie',
        'layout': {
          'columns': 1,
          'widgets': [
            {'id': 'next', 'type': 'lesson'},
          ],
        },
      }, expectedGeneration: null);
    await pumpLocalApp(tester, workspace);
    await tester.tap(find.text('Écran'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Géométrie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Projeter'));
    await tester.pumpAndSettle();
    final q.QuillController controller = tester.widget<q.QuillEditor>(find.byType(q.QuillEditor)).controller;
    check(controller.readOnly).isTrue;
    check(controller.document.toDelta().first.attributes?['bold']).equals(true);
    check(controller.document.toDelta().toList()[2].attributes?['underline']).equals(true);
    check(find.text('Apporter le compas.').hitTestable().evaluate()).isEmpty;
    check(find.text('Exercice 2').hitTestable().evaluate()).isEmpty;
    await tester.tap(find.text('Travail pour cette séance'));
    await tester.pumpAndSettle();
    check(find.text('Apporter le compas.').hitTestable().evaluate()).isNotEmpty;
    check(find.text('Exercice 2').hitTestable().evaluate()).isEmpty;
    await tester.tap(find.text('Travail à faire'));
    await tester.pumpAndSettle();
    check(find.text('Exercice 2').hitTestable().evaluate()).isNotEmpty;
    check(find.text('Pour le mercredi 16 décembre').hitTestable().evaluate()).isNotEmpty;
    check(find.text('Apporter le compas.').hitTestable().evaluate()).isNotEmpty;
  });

  testWidgets('ouvrir la prochaine séance depuis la projection affiche sa fiche du carnet', (tester) async {
    final LocalTestWorkspace workspace = LocalTestWorkspace();
    final String scope = workspace.session!.scope;
    final DateTime start = DateTime.now().subtract(const Duration(minutes: 5));
    workspace.store
      ..edit(scope, 'lesson', {'kind': 'lesson', 'title': 'Triangles', 'lessonTitle': 'Construction au compas', 'start': start.toIso8601String()}, expectedGeneration: null)
      ..edit(scope, 'board', {
        'kind': 'board',
        'title': 'Atelier géométrie',
        'layout': {
          'columns': 1,
          'widgets': [
            {'id': 'next', 'type': 'lesson'},
          ],
        },
      }, expectedGeneration: null);
    await pumpLocalApp(tester, workspace);
    await tester.tap(find.text('Écran'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atelier géométrie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Projeter'));
    await tester.pumpAndSettle();
    check(find.text('Construction au compas').evaluate().length).equals(1);
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    check(tester.widget<EntryEditor>(find.byType(EntryEditor)).entry?.id).equals('lesson');
  });

  testWidgets('la projection reçoit le cahier de la prochaine séance sans ouvrir la fiche', (tester) async {
    const owner = Session(origin: 'https://college.example.invalid', email: 'prof@example.invalid', token: 'session');
    final gate = Completer<void>();
    final reads = <String>[];
    final DateTime start = DateTime.now().subtract(const Duration(minutes: 5));
    final Json data = {'kind': 'lesson', 'title': 'Mathématiques', 'schoolId': 'college', 'start': start.toIso8601String()};
    final client = MockClient((request) async {
      if (request.url.path == '/api/integrations/teacher' && request.method == 'POST') {
        final body = jsonDecode(request.body) as Json;
        check(body['action']).equals('read');
        reads.add(body['itemId'] as String);
        await gate.future;
        return http.Response(
          jsonEncode({
            'item': {
              'id': 'lesson',
              'revision': 2,
              'deleted': false,
              'data': {...data, 'lessonTitle': 'Les triangles', 'content': 'Tracer une hauteur.'},
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 200);
    });
    addTearDown(client.close);
    final workspace = LocalTestWorkspace(api: AgendaApi(client: client))..session = owner;
    workspace.store
      ..receive(owner.scope, {'id': 'lesson', 'revision': 1, 'deleted': false, 'data': data})
      ..receive(owner.scope, {
        'id': 'later',
        'revision': 1,
        'deleted': false,
        'data': {...data, 'start': start.add(const Duration(hours: 2)).toIso8601String()},
      })
      ..edit(owner.scope, 'board', {
        'kind': 'board',
        'title': 'Ma projection',
        'layout': {
          'columns': 1,
          'widgets': [
            {'id': 'next', 'type': 'lesson'},
          ],
        },
      }, expectedGeneration: null);
    await pumpLocalApp(tester, workspace);
    await tester.tap(find.text('Écran'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ma projection'));
    await tester.pumpAndSettle();
    check(reads).deepEquals(['lesson']);
    await tester.tap(find.text('Projeter'));
    await tester.pumpAndSettle();
    final Future<Json> shared = workspace.readLesson(owner, 'lesson');
    gate.complete();
    await tester.pumpAndSettle();
    await shared;
    check(find.text('Les triangles').evaluate().length).equals(1);
    check(find.text('Tracer une hauteur.').evaluate().length).equals(1);
    check(reads).deepEquals(['lesson']);
  });

  testWidgets('les nouveaux modules se projettent et réagissent pendant la séance', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 2400);
    addTearDown(tester.view.reset);
    final Entry board = entry('board', {
      'kind': 'board',
      'title': 'Atelier triangles',
      'layout': {
        'columns': 2,
        'widgets': [
          {'id': 'h', 'type': 'clock'},
          {'id': 'hs', 'type': 'clock', 'showSeconds': true},
          {'id': 'w', 'type': 'stopwatch'},
          {'id': 'a', 'type': 'analog', 'showSeconds': true},
          {'id': 'c', 'type': 'countdown', 'date': formatDay(DateTime.now().add(const Duration(days: 3))), 'text': 'le contrôle'},
          {'id': 's', 'type': 'steps', 'text': 'Lire\nChercher\nComparer'},
          {'id': 'l', 'type': 'lesson'},
          {'id': 'q', 'type': 'qr', 'url': 'https://www.geogebra.org/classic', 'text': 'GeoGebra'},
          {'id': 'g', 'type': 'groups', 'text': 'Ada\nBen\nCléo\nDan', 'groupBy': 'count', 'groupValue': 2},
        ],
      },
    });
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('fr', 'FR'),
          localizationsDelegates: FLocalizations.localizationsDelegates,
          supportedLocales: FLocalizations.supportedLocales,
          builder: (context, child) => LatteFrame(child: child),
          home: BoardPage(entry: board, onOpenLesson: (_) async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    check(find.textContaining(RegExp(r'^\d{2}:\d{2}:\d{2}$')).evaluate().length).equals(1);
    final Finder titles = find.widgetWithText(FCheckbox, 'Afficher les titres des modules');
    check(tester.widget<FCheckbox>(titles).value).isTrue;
    final Finder previewTitle = find.descendant(of: find.byType(BoardCanvas), matching: find.text('Horloge analogique'));
    check(previewTitle.evaluate().length).equals(1);
    await tester.ensureVisible(titles);
    await tester.tap(titles);
    await tester.pumpAndSettle();
    check(previewTitle.evaluate().isEmpty).isTrue;
    await tester.ensureVisible(find.text('Projeter'));
    await tester.tap(find.text('Projeter'));
    await tester.pumpAndSettle();
    check(tester.takeException()).isNull;
    check(find.textContaining(RegExp(r'^\d{2}:\d{2}:\d{2}$')).evaluate().length).equals(1);
    check(find.text('Horloge analogique').evaluate().isEmpty).isTrue;
    check(tester.widget<BoardAnalogClock>(find.byType(BoardAnalogClock)).seconds).isTrue;
    check(tester.getRect(find.text('Démarrer')).left).isGreaterThan(tester.getRect(find.text('0:00')).right);
    check(find.text('3').evaluate().isNotEmpty).isTrue;
    check(find.text('jours avant le contrôle').evaluate().isNotEmpty).isTrue;
    check(find.text('Aucune autre séance aujourd’hui.').evaluate().isNotEmpty).isTrue;
    check(find.text('GeoGebra').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.text('Former les groupes'));
    await tester.pump();
    check(find.text('Groupe 2').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.bySemanticsLabel('Étape suivante'));
    await tester.pump();
    check(find.text('Étape 2 sur 3').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.text('Démarrer'));
    await tester.pump(const Duration(seconds: 1));
    check(find.text('Pause').evaluate().isNotEmpty).isTrue;
    check(tester.takeException()).isNull;
  });
}
