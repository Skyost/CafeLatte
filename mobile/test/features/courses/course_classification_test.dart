import 'package:cafe_latte/features/courses/presentation/course_classification.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

import '../../support/local_app.dart';

void main() {
  setUpAll(prepareLocalApp);

  testWidgets('un nom vide ou déjà pris garde le classement ouvert et permet de corriger la saisie', (tester) async {
    final workspace = LocalTestWorkspace();
    await pumpLocalApp(tester, workspace);
    tester.state<NavigatorState>(find.byType(Navigator).last).push<void>(MaterialPageRoute(builder: (_) => const CourseClassification()));
    await tester.pumpAndSettle();
    final Finder save = find.text('Enregistrer');
    final Finder name = find.byType(EditableText);
    await tester.tap(find.text('Nouveau niveau'));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Indiquez un nom.'), findsOneWidget);
    expect(workspace.entries.where((e) => e.kind == 'courseLevel'), isEmpty);
    await tester.enterText(name, 'Sixième');
    await tester.tap(save);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nouveau niveau'));
    await tester.pumpAndSettle();
    await tester.enterText(name, ' sixième ');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Ce nom existe déjà.'), findsOneWidget);
    await tester.enterText(name, 'Cinquième');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(save, findsNothing);
    expect(workspace.entries.where((e) => e.kind == 'courseLevel').map((e) => e.title), unorderedEquals(['Sixième', 'Cinquième']));
  });

  testWidgets('annuler un nouveau niveau ne crée rien', (tester) async {
    final workspace = LocalTestWorkspace();
    await pumpLocalApp(tester, workspace);
    tester.state<NavigatorState>(find.byType(Navigator).last).push<void>(MaterialPageRoute(builder: (_) => const CourseClassification()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nouveau niveau'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Sixième');
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('Enregistrer'), findsNothing);
    expect(workspace.entries.where((e) => e.kind == 'courseLevel'), isEmpty);
  });
}
