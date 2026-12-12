import 'dart:async';

import 'package:cafe_latte/features/editor/presentation/entry_editor.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

import '../../support/local_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(prepareLocalApp);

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
