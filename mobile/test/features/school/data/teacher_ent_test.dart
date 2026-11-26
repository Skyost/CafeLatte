import 'dart:convert';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/school/presentation/teacher_portal.dart';
import 'package:checks/checks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../../support/finder_checks.dart';

void main() {
  testWidgets(
    'le QR reste accessible après l’ouverture de l’ENT ou du portail professeur',
    (tester) async {
      Future<void> tapVisible(Finder target) async {
        await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      final opened = <String>[];
      final sent = <Json>[];
      const browser = MethodChannel('plugins.flutter.io/url_launcher');
      final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(browser, (call) async {
        check(call.method).equals('launch');
        opened.add(call.arguments['url'] as String);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(browser, null));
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
        sent.add(jsonDecode(request.body) as Json);
        return http.Response(jsonEncode({'entUrl': 'https://0352318e.index-education.net/pronote/professeur.html'}), 200);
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
      check(find.text('ENT')).findsNothing();
      check(find.text('Importer')).findsOne();
      check(find.text('Identifiant PRONOTE')).findsOne();
      final Finder help = find.text('Où trouver mon QR code ?');
      await tapVisible(help);
      final Finder select = find.text('Espace Professeurs PRONOTE');
      await tapVisible(select);
      await tester.tap(find.text('Toutatice · Bretagne').last);
      await tester.pumpAndSettle();
      final Finder openEnt = find.text('Ouvrir mon ENT');
      await tapVisible(openEnt);
      check(opened).deepEquals(['https://www.toutatice.fr/']);
      check(sent).isEmpty;
      check(find.text('Importer')).findsOne();

      final Finder provider = find.text('Toutatice · Bretagne');
      await tapVisible(provider);
      await tester.tap(select.last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byWidgetPredicate((widget) => widget is EditableText && !widget.readOnly), '0352318E');
      final Finder openPortal = find.text('Ouvrir mon portail professeur');
      await tapVisible(openPortal);
      check(sent).deepEquals([
        {'action': 'entStart', 'portal': '0352318E'},
      ]);
      check(opened.last).equals('https://0352318e.index-education.net/pronote/professeur.html');
      check(find.text('Importer')).findsOne();
    },
  );
}
