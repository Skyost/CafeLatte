import 'package:cafe_latte/features/editor/presentation/entry_editor.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:checks/checks.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import '../../support/finder_checks.dart';
import '../../support/local_app.dart';

/// Open a local lesson and leave the title ready for editing.
Future<LocalTestWorkspace> _open(WidgetTester tester, {bool withDocument = false}) async {
  final workspace = LocalTestWorkspace();
  workspace.store.edit(workspace.session!.scope, 'lesson', {
    'kind': 'lesson',
    'title': 'Calcul',
    if (withDocument)
      'attachments': [
        {'label': 'Énoncé', 'url': 'https://example.org/fiche'},
      ],
    'start': clock.now().toIso8601String(),
  }, expectedGeneration: null);
  await pumpLocalApp(tester, workspace);
  await tester.tap(find.text('Calcul').first);
  await tester.pumpAndSettle();
  return workspace;
}

void main() {
  setUpAll(prepareLocalApp);

  testWidgets('les deux retours permettent de reprendre la saisie ou de l’enregistrer', (tester) async {
    final LocalTestWorkspace workspace = await _open(tester);
    await tester.enterText(find.byType(EditableText).first, 'Géométrie');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer la saisie'));
    await tester.pumpAndSettle();
    check(find.text('Géométrie')).findsOne();
    check(workspace.entries.single.title).equals('Calcul');
    await tester.tap(find.bySemanticsLabel('Retour').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer').last);
    await tester.pumpAndSettle();
    check(find.byType(EntryEditor)).findsNothing();
    check(workspace.entries.single.title).equals('Géométrie');
  });

  testWidgets('ajouter un devoir place le curseur dans sa consigne', (tester) async {
    await _open(tester);
    final Finder add = find.text('Ajouter un devoir');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    final Finder instructions = find.ancestor(of: find.text('Consigne'), matching: find.byType(FTextField)).last;
    final EditableText field = tester.widget(find.descendant(of: instructions, matching: find.byType(EditableText)));
    check(field.focusNode.hasFocus).isTrue;
  });

  testWidgets('dupliquer conserve le brouillon d’origine et copie aussi la tâche en attente', (tester) async {
    final LocalTestWorkspace workspace = await _open(tester);
    await tester.enterText(find.byType(EditableText).first, 'Géométrie');
    await tester.enterText(find.byType(EditableText).at(1), 'Sortir les compas');
    await tester.pumpAndSettle();
    await tester.tap(find.text('À préparer'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Dupliquer').first);
    await tester.pumpAndSettle();
    check(find.text('Géométrie')).findsOne();
    check(find.text('Sortir les compas')).findsOne();
    await tester.enterText(find.byType(EditableText).first, 'Deuxième séance');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    check(find.text('Géométrie')).findsOne();
    final Entry copy = workspace.entries.singleWhere((e) => e.id != 'lesson');
    check(copy.title).equals('Deuxième séance');
    check((copy.data['todos'] as List).single['text']).equals('Sortir les compas');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abandonner les modifications'));
    await tester.pumpAndSettle();
    check(find.byType(EntryEditor)).findsNothing();
    check(workspace.entries.singleWhere((e) => e.id == 'lesson').title).equals('Calcul');
  });

  testWidgets('parcourir les sections sans rien changer ne déclenche pas d’avertissement', (tester) async {
    await _open(tester);
    await tester.tap(find.text('Horaires, classe et rappel'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Aller au cahier de textes').first);
    await tester.pumpAndSettle();
    check(find.text('Titre de la séance').hitTestable()).findsOne();
    check(find.text('Enregistrer').hitTestable()).findsOne();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    check(find.byType(EntryEditor)).findsNothing();
  });

  testWidgets('renommer puis replier un document conserve la modification à la sortie', (tester) async {
    final LocalTestWorkspace workspace = await _open(tester, withDocument: true);
    final Finder pencil = find.bySemanticsLabel('Modifier Énoncé').first;
    await tester.ensureVisible(pencil);
    await tester.pumpAndSettle();
    await tester.tap(pencil);
    await tester.pumpAndSettle();
    final Finder name = find.byWidgetPredicate((widget) => widget is EditableText && widget.controller.text == 'Énoncé');
    await tester.enterText(name, 'Exercices');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Replier Exercices').first);
    await tester.pumpAndSettle();
    check(find.text('Exercices')).findsOne();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    check(find.text('Continuer la saisie')).findsOne();
    await tester.tap(find.text('Enregistrer').last);
    await tester.pumpAndSettle();
    check((workspace.entries.single.data['attachments'] as List).single['label']).equals('Exercices');
  });
}
