import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import '../../support/finder_checks.dart';
import '../../support/local_app.dart';

void main() {
  setUpAll(prepareLocalApp);

  testWidgets('un lien s’ajoute depuis une page, comme les autres fiches', (tester) async {
    final workspace = LocalTestWorkspace();
    await pumpLocalApp(tester, workspace);
    await tester.tap(find.text('Liens').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter un lien').last);
    await tester.pumpAndSettle();
    check(find.byType(FDialog)).findsNothing();
    check(find.bySemanticsLabel('Retour')).findsOne();

    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    check(find.text('Indiquez un nom.')).findsOne();

    await tester.enterText(find.byType(EditableText).at(0), 'ENT du collège');
    await tester.enterText(find.byType(EditableText).at(1), 'https://ent.example.fr');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    check(find.text('ENT du collège')).findsOne();
    check(workspace.entries.single.data['url']).equals('https://ent.example.fr');
  });
}
