import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/finder_checks.dart';
import '../../support/local_app.dart';

void main() {
  setUpAll(prepareLocalApp);

  /// Opens the library of a notebook holding [entries], on a phone.
  Future<void> openLibrary(WidgetTester tester, Map<String, Map<String, dynamic>> entries) async {
    final workspace = LocalTestWorkspace()..session = const Session.local();
    for (final MapEntry(key: id, value: data) in entries.entries) {
      workspace.store.edit(workspace.session!.scope, id, data, expectedGeneration: null);
    }
    await pumpLocalApp(tester, workspace);
    await tester.tap(find.text('Séances'));
    await tester.pumpAndSettle();
  }

  testWidgets('l’import propose les séances remplies et les trie par date', (tester) async {
    // Arrange
    Map<String, dynamic> lesson(String day, [Map<String, dynamic> content = const {}]) => {'kind': 'lesson', 'title': 'Maths', 'start': '${day}T08:00:00.000Z', ...content};
    await openLibrary(tester, {
      'ancienne': lesson('2026-03-02', {'lessonTitle': 'Angles'}),
      'recente': lesson('2026-03-09', {'content': 'Construire un triangle.', 'lessonTitle': 'Triangles'}),
      'devoir': lesson('2026-03-05', {'title': 'Devoir seul', 'homework': 'Exercice 4'}),
      'vide': lesson('2026-03-10', {'title': 'Séance vide'}),
    });

    // Act
    await tester.tap(find.text('Depuis l’agenda'));
    await tester.pumpAndSettle();

    // Assert
    double top(String text) => tester.getTopLeft(find.textContaining(text).first).dy;
    check(find.textContaining('Séance vide')).findsNothing();
    check(top('Triangles')).isLessThan(top('Devoir seul'));
    check(top('Devoir seul')).isLessThan(top('Angles'));
    await tester.tap(find.text('Plus anciennes'));
    await tester.pumpAndSettle();
    check(top('Angles')).isLessThan(top('Triangles'));
    await tester.enterText(find.byType(EditableText), '9 mars');
    await tester.pumpAndSettle();
    check(find.textContaining('Triangles')).findsOne();
    check(find.textContaining('Angles')).findsNothing();
  });

  testWidgets('le choix du niveau attend la première fiche, puis range la liste par niveau', (tester) async {
    await openLibrary(tester, {
      'niveau': {'kind': 'courseLevel', 'title': 'Cinquième'},
    });
    check(find.text('Aucune fiche de séance pour l’instant.')).findsOne();
    check(find.text('Niveau')).findsNothing();
    check(find.text('Importer un export de séances')).findsOne();
    await tester.pumpWidget(const SizedBox.shrink());

    await openLibrary(tester, {
      'niveau': {'kind': 'courseLevel', 'title': 'Cinquième'},
      'libre': {'kind': 'course', 'title': 'Atelier libre'},
      'fiche': {'kind': 'course', 'title': 'Zoom sur les angles', 'levelId': 'niveau'},
    });
    check(find.text('Niveau')).findsOne();
    check(tester.getTopLeft(find.text('Zoom sur les angles')).dy).isLessThan(tester.getTopLeft(find.text('Non classé')).dy);
    check(tester.getTopLeft(find.text('Non classé')).dy).isLessThan(tester.getTopLeft(find.text('Atelier libre')).dy);
  });

  testWidgets('une nouvelle tâche n’a pas d’échéance tant qu’on ne la demande pas', (tester) async {
    await openLibrary(tester, {});
    await tester.tap(find.text('Pense-bête'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter').first);
    await tester.pumpAndSettle();
    check(find.text('Ajouter une échéance')).findsOne();
    check(find.text('Échéance')).findsNothing();
    check(find.text('Notes')).findsOne();
    await tester.tap(find.text('Ajouter une échéance'));
    await tester.pumpAndSettle();
    check(find.text('Échéance')).findsOne();
    check(find.text('Notes')).findsOne();
  });
}
