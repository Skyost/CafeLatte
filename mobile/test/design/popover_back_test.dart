import 'package:cafe_latte/design/widgets/day_field.dart';
import 'package:cafe_latte/features/editor/presentation/entry_editor.dart';
import 'package:checks/checks.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import '../support/finder_checks.dart';
import '../support/local_app.dart';

void main() {
  setUpAll(prepareLocalApp);

  testWidgets('le retour ferme le menu de l’agenda sans quitter l’application', (tester) async {
    final workspace = LocalTestWorkspace();
    await pumpLocalApp(tester, workspace);
    await tester.tap(find.bySemanticsLabel('Options de l’agenda'));
    await tester.pumpAndSettle();
    check(find.text('Exporter en PDF')).findsOne();

    final bool handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    check(handled).isTrue;
    check(find.text('Exporter en PDF')).findsNothing();
  });

  testWidgets('le geste de retour ferme le menu sans quitter l’application', (tester) async {
    final workspace = LocalTestWorkspace();
    await pumpLocalApp(tester, workspace);
    await tester.tap(find.bySemanticsLabel('Options de l’agenda'));
    await tester.pumpAndSettle();

    // Android hands the touch at the edge to the application, then cancels it once the gesture is recognized.
    final TestGesture touch = await tester.startGesture(const Offset(2, 600));
    await touch.cancel();
    await tester.pumpAndSettle();
    final bool handled = await tester.binding.handlePopRoute();

    check(handled).isTrue;
    check(find.text('Exporter en PDF')).findsNothing();
    check(await tester.binding.handlePopRoute()).equals(false);
  });

  testWidgets('le retour ferme le calendrier d’un champ avant de proposer de quitter la saisie', (tester) async {
    final workspace = LocalTestWorkspace();
    workspace.store.edit(workspace.session!.scope, 'lesson', {
      'kind': 'lesson',
      'title': 'Calcul',
      'start': clock.now().toIso8601String(),
    }, expectedGeneration: null);
    await pumpLocalApp(tester, workspace);
    await tester.tap(find.text('Calcul').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'Géométrie');
    await tester.ensureVisible(find.byType(DayField).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DayField).first);
    await tester.pumpAndSettle();
    check(find.byType(FCalendar)).findsOne();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    check(find.byType(FCalendar)).findsNothing();
    check(find.text('Continuer la saisie')).findsNothing();
    check(find.byType(EntryEditor)).findsOne();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    check(find.text('Continuer la saisie')).findsOne();
  });
}
