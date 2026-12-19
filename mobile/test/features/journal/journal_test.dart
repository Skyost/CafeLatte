import 'dart:convert';

import 'package:cafe_latte/app.dart';
import 'package:cafe_latte/features/journal/data/journal_conflict.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:checks/checks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../support/silent_reminders.dart';

class TestWorkspace extends Workspace {
  TestWorkspace(http.Client client)
    : super(
        api: AgendaApi(client: client),
        reminders: SilentReminderScheduler(),
      ) {
    session = const Session(
      origin: 'https://instance.example',
      email: 'prof@example.test',
      token: 'jeton',
    );
    store = AgendaStore(db: sqlite3.openInMemory());
    ready = true;
  }

  @override
  Future<void> initialize() async {}
}

http.Response reply(Object value) => http.Response.bytes(utf8.encode(jsonEncode(value)), 200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await (FontLoader('DM Sans')..addFont(rootBundle.load('assets/fonts/DMSans-Regular.ttf'))).load();
    await (FontLoader('DM Serif Text')..addFont(rootBundle.load('assets/fonts/DMSerifText-Regular.ttf'))).load();
  });

  test('un choix groupé périmé ou une modification hors ligne bloque tout le lot', () async {
    final TestWorkspace w = TestWorkspace(MockClient((request) async => fail(request.url.path)));
    addTearDown(w.store.db.close);
    w.journal.report([
      for (final String id in ['a', 'b']) JournalConflict(itemId: id, revision: 1, remoteVersion: 'r1', local: {}, remote: {}),
    ], version: 'v2');
    await expectLater(w.resolveAllJournals('v1', useRemote: false), throwsStateError);
    w.store.edit(w.session!.scope, 'b', {'kind': 'lesson', 'title': 'Brouillon'}, expectedGeneration: null);
    await expectLater(w.resolveAllJournals('v2', useRemote: true), throwsStateError);
    check(w.entries.single.dirty).isTrue;
    check(w.journal.conflicts.length).equals(2);
  });

  testWidgets('sur téléphone, le choix groupé demande confirmation puis résout la liste en une seule requête', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final List<Object?> choices = [];
    final TestWorkspace w = TestWorkspace(
      MockClient((request) async {
        switch (request.url.path) {
          case '/api/items':
            return reply({'items': []});
          case '/api/integrations/journal/sync':
            return reply({'status': 'ready', 'conflicts': choices.isEmpty ? 2 : 0});
          case '/api/integrations/journal/conflicts':
            return reply({
              'version': 'v2',
              'conflicts': [
                for (final String id in ['a', 'b'])
                  {
                    'itemId': id,
                    'revision': 1,
                    'remoteVersion': 'r1',
                    'local': {'content': 'Local'},
                    'remote': {'content': 'Distant'},
                  },
              ],
            });
          case '/api/integrations/journal/resolve-all':
            choices.add(jsonDecode(request.body));
            return reply({'resolved': 2});
          default:
            fail(request.url.path);
        }
      }),
    );
    addTearDown(w.store.db.close);
    await w.sync();
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => w)], child: const LatteApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comparer 2 séances avec PRONOTE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Garder Café Latte pour tous'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    check(choices).isEmpty;
    await tester.tap(find.text('Garder PRONOTE pour tous'));
    await tester.pumpAndSettle();
    expect(find.text('Garder PRONOTE pour les 2 séances ?'), findsOneWidget);
    await tester.tap(find.text('Conserver PRONOTE').last);
    await tester.pumpAndSettle();
    check(choices.single).isA<Map<dynamic, dynamic>>().deepEquals({'version': 'v2', 'choice': 'remote'});
    expect(find.text('Toutes les séances sont à jour.'), findsOneWidget);
  });

  testWidgets('une modification non envoyée repart seule au retour du réseau', (tester) async {
    bool online = false;
    final w = TestWorkspace(
      MockClient((request) async {
        if (!online) {
          throw http.ClientException('hors ligne');
        }
        return switch (request.method) {
          'GET' => reply({'items': []}),
          'PUT' => reply({
            'item': {'id': 'cours', 'revision': 1, 'deleted': false, 'data': jsonDecode(request.body)['data']},
          }),
          _ => reply({'conflicts': []}),
        };
      }),
    );
    addTearDown(w.store.db.close);
    w.store.edit(w.session!.scope, 'cours', {'kind': 'lesson', 'title': 'Mesures'}, expectedGeneration: null);
    await w.sync();
    check(w.entries.single.dirty).equals(true);
    check(w.notice).isNotNull();

    online = true;
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();

    check(w.entries.single.dirty).equals(false);
    check(w.notice).isNull;
  });

  test('une panne PRONOTE laisse le changement disponible sur le serveur Café Latte', () async {
    final calls = <String>[];
    final w = TestWorkspace(
      MockClient((request) async {
        calls.add(request.url.path);
        if (request.method == 'GET') {
          return reply({'items': []});
        }
        if (request.method == 'PUT') {
          return reply({
            'item': {
              'id': 'cours',
              'revision': 1,
              'deleted': false,
              'data': jsonDecode(request.body)['data'],
            },
          });
        }
        check(request.url.path).equals('/api/integrations/journal/sync');
        check(request.method).equals('POST');
        check(jsonDecode(request.body) as Map<String, dynamic>).isEmpty;
        return http.Response('{}', 503);
      }),
    );
    addTearDown(w.store.db.close);
    w.store.edit(w.session!.scope, 'cours', {
      'kind': 'lesson',
      'title': 'Mesures',
      'content': 'Aires',
    }, expectedGeneration: null);
    await w.sync();
    check(calls).isA<Iterable<dynamic>>().deepEquals([
      '/api/items',
      '/api/items/cours',
      '/api/integrations/journal/sync',
    ]);
    check(w.entries.single.dirty).equals(false);
    check(w.entries.single.revision).equals(1);
    check(w.notice).isNull;
    check(w.journal.notice).isNotNull().contains('PRONOTE');
  });
  test('le texte PRONOTE et le conflit sont chargés, puis la résolution est vérifiée par une nouvelle lecture', () async {
    var journalRead = false;
    var resolved = false;
    final Map<String, Object> conflict = {
      'itemId': 'cours',
      'revision': 2,
      'remoteVersion': 'r8',
      'local': {
        'content': 'Local',
        'homework': 'A',
      },
      'remote': {
        'content': 'PRONOTE',
        'homework': 'B',
      },
    };
    final w = TestWorkspace(
      MockClient((request) async {
        check(request.headers['Authorization']).equals('Bearer jeton');
        switch (request.url.path) {
          case '/api/items':
            return reply({
              'items': [
                {
                  'id': 'cours',
                  'deleted': false,
                  'revision': resolved
                      ? 3
                      : journalRead
                      ? 2
                      : 1,
                  'data': {
                    'kind': 'lesson',
                    'title': 'Les mesures',
                    'content': resolved
                        ? 'PRONOTE'
                        : journalRead
                        ? 'Local'
                        : 'Avant',
                  },
                },
              ],
            });
          case '/api/integrations/journal/sync':
            journalRead = true;
            return reply({
              'status': 'ready',
              'pulled': 1,
              'pushed': 0,
              'conflicts': resolved ? 0 : 1,
            });
          case '/api/integrations/journal/conflicts':
            return reply({
              'conflicts': [conflict],
            });
          case '/api/integrations/journal/resolve':
            check(jsonDecode(request.body)).isA<Map<dynamic, dynamic>>().deepEquals({
              'itemId': 'cours',
              'revision': 2,
              'remoteVersion': 'r8',
              'choice': 'remote',
            });
            resolved = true;
            return reply({'ok': true});
          default:
            throw StateError(request.url.path);
        }
      }),
    );
    addTearDown(w.store.db.close);
    await w.sync();
    check(w.entries.single.data['content']).equals('Local');
    check(w.journal.conflicts.single.remote['homework']).equals('B');
    await w.resolveJournal(w.journal.conflicts.single, useRemote: true);
    check(w.journal.conflicts).isEmpty;
    check(w.entries.single.data['content']).equals('PRONOTE');
  });
}
