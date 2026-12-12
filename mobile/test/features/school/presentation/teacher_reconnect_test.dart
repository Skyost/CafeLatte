import 'dart:convert';

import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/design/widgets/service_panel.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/school/presentation/teacher_reconnect.dart';
import 'package:checks/checks.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart' show FButton;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../../support/finder_checks.dart';
import '../../../support/local_app.dart' show prepareLocalApp;

void main() {
  setUpAll(prepareLocalApp);

  testWidgets(
    'la liaison ouvre les modes de connexion et conserve la fiche au retour',
    (tester) async {
      const school = 'https://college.example.invalid/pronote/professeur.html';
      bool reachable = false;
      bool pinRequired = false;
      final client = MockClient((request) async {
        check(request.method).equals('GET');
        if (!reachable) {
          return http.Response('{}', 503);
        }
        return http.Response(
          jsonEncode({
            'schools': [
              {'portal': school, 'label': 'Professeur', if (pinRequired) 'challenge': 'pending'},
            ],
            'portal': school,
            'native': true,
          }),
          200,
        );
      });
      final w = Workspace(api: AgendaApi(client: client))
        ..store = AgendaStore(db: sqlite3.openInMemory())
        ..session = const Session(
          origin: 'https://instance.example.invalid',
          email: 'prof@example.invalid',
          token: 'jeton',
        );
      addTearDown(w.store.db.close);
      addTearDown(client.close);
      bool? result;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => w)],
          child: MaterialApp(
            builder: (context, child) => LatteFrame(child: child),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    const TextField(),
                    TextButton(
                      onPressed: () async {
                        result = await reconnectTeacher(context, w, school);
                      },
                      child: const Text('Aide'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Préparation en cours');
      await tester.tap(find.text('Aide'));
      await tester.pumpAndSettle();
      check(find.byType(ServicePanel)).findsOne();
      check(find.text('La connexion professeur est indisponible sur ce serveur.')).findsNothing();
      check(find.descendant(of: find.byType(ServicePanel), matching: find.text('Réessayer'))).findsOne();
      reachable = true;
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      check(find.byType(ServicePanel)).findsNothing();
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(320, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpAndSettle();
      for (final String label in ['QR code', 'Identifiant PRONOTE']) {
        final RenderParagraph paragraph = tester.renderObject(find.text(label));
        final List<TextBox> boxes = paragraph.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: label.length));
        expect(boxes.map((box) => box.top).toSet(), hasLength(1), reason: label);
      }
      final Rect scan = tester.getRect(find.ancestor(of: find.text('Scanner le QR'), matching: find.byType(FButton)));
      final Rect picker = tester.getRect(find.ancestor(of: find.text('Importer'), matching: find.byType(FButton)));
      expect(scan.top, picker.top);
      expect(scan.size, picker.size);
      await tester.tap(find.bySemanticsLabel('Retour'));
      await tester.pumpAndSettle();
      check(result).equals(false);
      check(find.text('Préparation en cours')).findsOne();

      pinRequired = true;
      await tester.tap(find.text('Aide'));
      await tester.pumpAndSettle();
      check(find.text('Vérifier le PIN')).findsOne();
      check(find.text('Scanner le QR')).findsNothing();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      check(find.text('Scanner le QR')).findsOne();
    },
  );
}
