import 'package:cafe_latte/features/board/presentation/board_page.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/finder_checks.dart';
import '../../support/local_app.dart';

/// Opens the editor of a saved class screen.
Future<LocalTestWorkspace> _open(WidgetTester tester) async {
  final workspace = LocalTestWorkspace();
  workspace.store.edit(workspace.session!.scope, 'board', {
    'kind': 'board',
    'title': 'Évaluation',
    'layout': {
      'mode': 'free',
      'columns': 3,
      'widgets': [
        {'id': 'c', 'type': 'instruction', 'text': 'Silence', 'span': 2},
      ],
    },
  }, expectedGeneration: null);
  await pumpLocalApp(tester, workspace);
  final NavigatorState navigator = tester.state(find.byType(Navigator).first);
  navigator.push(
    PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => BoardPage(entry: workspace.entries.single, onOpenLesson: (_) async {}),
    ),
  );
  await tester.pumpAndSettle();
  return workspace;
}

void main() {
  setUpAll(prepareLocalApp);

  testWidgets('redimensionner l’écran avec un texte agrandi ne modifie pas son opacité', (tester) async {
    await _open(tester);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    tester.view.physicalSize = const Size(320, 680);
    await tester.pumpAndSettle();
    check(tester.takeException()).isNull;
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    check(find.byType(BoardPage)).findsNothing();
  });

  testWidgets('un écran de classe inchangé se quitte sans question', (tester) async {
    await _open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    check(find.byType(BoardPage)).findsNothing();
  });

  testWidgets('quitter un écran modifié propose de reprendre ou d’enregistrer', (tester) async {
    final LocalTestWorkspace workspace = await _open(tester);
    await tester.enterText(find.byType(EditableText).first, 'Contrôle');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer la saisie'));
    await tester.pumpAndSettle();
    check(find.byType(BoardPage)).findsOne();

    await tester.tap(find.bySemanticsLabel('Retour').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer').last);
    await tester.pumpAndSettle();

    check(find.byType(BoardPage)).findsNothing();
    check(workspace.entries.single.title).equals('Contrôle');
  });

  testWidgets('abandonner les modifications laisse l’écran enregistré intact', (tester) async {
    final LocalTestWorkspace workspace = await _open(tester);
    await tester.enterText(find.byType(EditableText).first, 'Contrôle');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abandonner les modifications'));
    await tester.pumpAndSettle();
    check(find.byType(BoardPage)).findsNothing();
    check(workspace.entries.single.title).equals('Évaluation');
  });
}
