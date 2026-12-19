import 'dart:convert';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/editor/domain/event_content.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/school/presentation/journal_publication_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/local_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(prepareLocalApp);

  for (final bool replace in [false, true]) {
    testWidgets('save the pasted lesson before sending from ${replace ? 'the editor' : 'a long press'}', (tester) async {
      const channel = MethodChannel('fr.cafelatte/event-clipboard');
      final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => 'marque');
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final calls = <String>[];
      final client = MockClient((request) async {
        final Json input = request.body.isEmpty ? {} : jsonDecode(request.body) as Json;
        Json response = {'items': [], 'status': 'ready', 'conflicts': 0};
        if (request.method == 'PUT') {
          calls.add('save');
          response = {
            'item': {...input, 'id': 'lesson', 'revision': 2},
          };
        } else if (input['action'] == 'read' || input['action'] == 'write') {
          final String? field = input['field'] as String?;
          if (field != null) {
            calls.add(field);
          }
          response = {
            'provider': 'device',
            'automaticPublication': true,
            'published': field != null,
            'fields': {
              'content': {'state': field == null ? 'write' : 'equal'},
              'homework': {'state': field == 'homework' ? 'equal' : 'write'},
            },
          };
        }
        return http.Response(jsonEncode(response), 200);
      });
      addTearDown(client.close);
      const session = Session(origin: 'https://cafe.example', email: 'prof@example.test', token: 'test');
      final workspace = LocalTestWorkspace(api: AgendaApi(client: client))..session = session;
      workspace.store.receive(session.scope, {
        'id': 'lesson',
        'revision': 1,
        'deleted': false,
        'data': {
          'kind': 'lesson',
          'title': 'Destination',
          'start': DateTime.now().toUtc().toIso8601String(),
          'schoolId': 'college',
          'content': 'Avant',
          'homework': 'Lire.',
        },
      });
      await pumpLocalApp(tester, workspace);
      await workspace.eventClipboard.copy(
        EventContent.snapshot(
          source: 'Source',
          blocks: [
            {
              'title': 'Angles',
              'ops': [
                {'insert': 'Construire.\n'},
              ],
            },
          ],
          assignments: [
            {'text': 'Tracer.'},
          ],
        ),
      );
      final Finder target = find.text('Destination').first;
      if (replace) {
        tester.view.physicalSize = const Size(320, 640);
        await tester.pumpAndSettle();
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
        final Finder menu = find.bySemanticsLabel('Coller').first;
        await tester.ensureVisible(find.text('Enregistrer et publier dans PRONOTE'));
        await tester.pumpAndSettle();
        expect(find.text('Enregistrer').hitTestable(), findsOneWidget);
        await tester.tap(find.bySemanticsLabel('Aller au cahier de textes').first);
        await tester.pumpAndSettle();
        await tester.tap(menu);
      } else {
        await tester.longPress(target);
      }
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.tap(find.text(replace ? 'Coller, remplacer et envoyer' : 'Coller et envoyer'));
      await tester.pumpAndSettle();
      expect(find.byType(JournalPublicationPage), findsOneWidget);
      expect(calls, ['save', 'content', 'homework']);
      final Json saved = workspace.store.get(session.scope, 'lesson')!.data;
      expect(saved['content'], replace ? 'Construire.' : 'Avant');
      expect(saved['homework'], replace ? 'Tracer.' : 'Lire.\n\nTracer.');
      expect(tester.takeException(), isNull);
    });
  }
}
