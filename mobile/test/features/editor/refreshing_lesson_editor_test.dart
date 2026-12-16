import 'dart:async';

import 'package:cafe_latte/features/editor/presentation/entry_editor.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

import '../../support/local_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(prepareLocalApp);

  testWidgets('a linked lesson keeps the visibility selection through a background refresh', (tester) async {
    final workspace = LocalTestWorkspace()..session = const Session(origin: 'https://cafe.example', email: 'prof@example.test', token: 'test');
    await pumpLocalApp(tester, workspace);
    final read = Completer<LessonObservation>();
    Entry lesson(int revision) => Entry(
      id: 'lesson',
      revision: revision,
      generation: revision,
      dirty: false,
      deleted: false,
      conflict: null,
      data: {'title': 'Mathématiques', 'kind': 'lesson', 'schoolId': 'college', 'start': '2026-12-18T07:20:00Z'},
    );
    tester
        .state<NavigatorState>(find.byType(Navigator).last)
        .push<void>(
          MaterialPageRoute(
            builder: (_) => RefreshingLessonEditor(entry: lesson(1), day: DateTime(2026, 12, 18), read: read.future),
          ),
        );
    await tester.pumpAndSettle();
    final Finder automatic = find.text('Par défaut dans PRONOTE', findRichText: true);
    await tester.scrollUntilVisible(
      automatic,
      300,
      scrollable: find.descendant(of: find.byType(EntryEditor), matching: find.byType(Scrollable)).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(automatic);
    await tester.pumpAndSettle();
    await tester.tap(find.text('À partir du…').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Visible à partir du'), findsOneWidget);
    read.complete((entry: lesson(2), notice: null, portal: null));
    await tester.pumpAndSettle();
    expect(find.textContaining('Visible à partir du'), findsOneWidget);
    await tester.ensureVisible(find.text('À partir du…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('À partir du…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dès l’envoi').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Visible à partir du'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final bool typing in [false, true]) {
    testWidgets('a delayed journal read preserves the reading position and any active draft (typing: $typing)', (tester) async {
      final workspace = LocalTestWorkspace();
      await pumpLocalApp(tester, workspace);
      final read = Completer<LessonObservation>();
      Entry lesson(int revision, String title) => Entry(
        id: 'lesson',
        revision: revision,
        generation: revision,
        dirty: false,
        deleted: false,
        conflict: null,
        data: {'title': 'MATHEMATIQUES - 5 1', 'group': '5 1', 'kind': 'lesson', 'lessonTitle': title, 'schoolId': 'college'},
      );
      tester
          .state<NavigatorState>(find.byType(Navigator).last)
          .push<void>(
            MaterialPageRoute(
              builder: (_) => RefreshingLessonEditor(entry: lesson(1, 'Cercles'), day: DateTime(2026, 12, 7), read: read.future),
            ),
          );
      await tester.pumpAndSettle();
      expect(find.text('MATHEMATIQUES'), findsOneWidget);
      expect(find.text('5 1'), findsOneWidget);
      expect(find.text('MATHEMATIQUES - 5 1'), findsNothing);
      Finder title(String text) => find.byWidgetPredicate((w) => w is EditableText && w.controller.text == text);
      final Finder localTitle = title('Cercles');
      expect(localTitle, findsOneWidget);
      final Finder list = find.descendant(of: find.byType(EntryEditor), matching: find.byType(Scrollable)).first;
      double offset() => tester.state<ScrollableState>(list).position.pixels;
      if (typing) {
        await tester.ensureVisible(localTitle);
        await tester.enterText(localTitle, 'Mon brouillon');
        await tester.pumpAndSettle();
      } else {
        await tester.drag(list, const Offset(0, -250));
        await tester.pumpAndSettle();
      }
      final double before = offset();
      expect(before, greaterThan(0));
      read.complete((entry: lesson(2, 'Triangles'), notice: null, portal: null));
      await tester.pumpAndSettle();
      expect(offset(), closeTo(before, 1));
      expect(title(typing ? 'Mon brouillon' : 'Triangles'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
