import 'dart:convert';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/school/presentation/teacher_portal.dart';
import 'package:checks/checks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../../support/finder_checks.dart';

void main() {
  testWidgets(
    'le téléphone envoie le portail ENT choisi avec son établissement',
    (tester) async {
      Json? sent;
      final client = MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'native': true,
                'portal': '',
                'entPortals': [
                  {
                    'id': 'toutatice',
                    'name': 'Toutatice · Bretagne',
                    'url': 'https://www.toutatice.fr/',
                  },
                ],
              }),
            ),
            200,
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
            },
          );
        }
        sent = jsonDecode(request.body) as Json?;
        return http.Response(
          '{"data":{"message":"Portail indisponible"}}',
          503,
        );
      });
      final w = Workspace(api: AgendaApi(client: client))
        ..store = AgendaStore(db: sqlite3.openInMemory())
        ..session = const Session(
          origin: 'https://carnet.example',
          email: 'prof@example.org',
          token: 'fixture',
        );
      addTearDown(w.store.db.close);
      addTearDown(client.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => w)],
          child: MaterialApp(
            builder: (context, child) => LatteFrame(child: child),
            home: const TeacherPortal(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('ENT'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).first, '0352318E');
      await tester.tap(find.text('Redirection automatique par PRONOTE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Toutatice · Bretagne').last);
      await tester.pumpAndSettle();
      check(find.text('Ouvrir la fenêtre du cahier de textes')).findsNothing();
      await tester.ensureVisible(find.text('Ouvrir mon ENT'));
      await tester.tap(find.text('Ouvrir mon ENT'));
      await tester.pumpAndSettle();
      check(sent).isA<Map<dynamic, dynamic>>().deepEquals({
        'action': 'entStart',
        'ent': 'toutatice',
        'portal': '0352318E',
      });
      await tester.scrollUntilVisible(
        find.text('Portail indisponible'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      check(find.text('Portail indisponible')).findsOne();
    },
  );
}
