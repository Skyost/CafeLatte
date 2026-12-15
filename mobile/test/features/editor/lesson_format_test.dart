import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_document.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_format_bar.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;

import '../../support/local_app.dart';

/// Open a narrow lesson with the first word selected.
Future<q.QuillController> _open(WidgetTester tester, {bool readOnly = false}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 720);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final q.QuillController controller = lessonController({'content': 'Tracer un triangle'})..readOnly = readOnly;
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('fr', 'FR'),
      localizationsDelegates: const [...FLocalizations.localizationsDelegates, q.FlutterQuillLocalizations.delegate],
      supportedLocales: FLocalizations.supportedLocales,
      builder: (context, child) => LatteFrame(child: child),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: LessonBodyEditor(controller: controller),
        ),
      ),
    ),
  );
  controller.updateSelection(const TextSelection(baseOffset: 0, extentOffset: 6), q.ChangeSource.local);
  await tester.pumpAndSettle();
  return controller;
}

/// Trigger a named toolbar action and wait for its menu or sheet.
Future<void> _press(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(prepareLocalApp);

  testWidgets('la seconde ligne se replie sans perdre la sélection ni les styles', (tester) async {
    final q.QuillController controller = await _open(tester);
    final Finder bar = find.byType(LessonFormatBar);
    final double compact = tester.getSize(bar).height;
    check(find.bySemanticsLabel('Couleur du texte').evaluate()).isEmpty;
    await _press(tester, 'Gras');
    await _press(tester, 'Afficher plus d’outils');
    check(tester.getSize(bar).height).equals(compact + 40);
    check(find.bySemanticsLabel('Couleur du texte').evaluate()).isNotEmpty;
    await _press(tester, 'Masquer les outils supplémentaires');
    check(tester.getSize(bar).height).equals(compact);
    check(controller.selection).equals(const TextSelection(baseOffset: 0, extentOffset: 6));
    check(controller.getSelectionStyle().attributes['bold']?.value).equals(true);
    tester.view.physicalSize = const Size(800, 720);
    await tester.pumpAndSettle();
    check(find.bySemanticsLabel('Afficher plus d’outils').evaluate()).isEmpty;
    check(find.bySemanticsLabel('Couleur du texte').evaluate()).isNotEmpty;
    check(tester.getSize(bar).height).equals(compact);
    check(tester.takeException()).isNull;
  });

  testWidgets('la couleur, le surlignage et le paragraphe restent compatibles avec le carnet web', (tester) async {
    final q.QuillController controller = await _open(tester);
    await _press(tester, 'Afficher plus d’outils');
    await _press(tester, 'Couleur du texte');
    await _press(tester, 'Bleu');
    await _press(tester, 'Surlignage');
    await _press(tester, 'Jaune');
    await _press(tester, 'Style de paragraphe');
    await tester.tap(find.text('Intertitre'));
    await tester.pumpAndSettle();
    await _press(tester, 'Alignement');
    await tester.tap(find.text('Centrer'));
    await tester.pumpAndSettle();

    final List<Json> ops = controller.document.toDelta().toJson();
    check(ops).deepEquals([
      {
        'insert': 'Tracer',
        'attributes': {'color': '#235cad', 'background': '#ffe985'},
      },
      {'insert': ' un triangle'},
      {
        'insert': '\n',
        'attributes': {'header': 2, 'align': 'center'},
      },
    ]);
    final q.QuillController reopened = lessonController({'content': 'Tracer un triangle', 'contentOps': ops});
    addTearDown(reopened.dispose);
    check(reopened.document.toDelta().toJson()).deepEquals(ops);
    await _press(tester, 'Effacer les styles du texte');
    final List<Json> cleared = controller.document.toDelta().toJson();
    check(cleared.first['insert']).equals('Tracer un triangle');
    check(cleared.last).deepEquals(ops.last);
    check(tester.takeException()).isNull;
  });

  testWidgets('annuler et rétablir restaurent la couleur choisie', (tester) async {
    final q.QuillController controller = await _open(tester);
    await _press(tester, 'Afficher plus d’outils');
    await _press(tester, 'Couleur du texte');
    await _press(tester, 'Rouge');
    final List<Json> colored = controller.document.toDelta().toJson();
    check(colored.first['attributes']).isA<Json>().deepEquals({'color': '#b33435'});
    await _press(tester, 'Annuler la dernière modification');
    check(controller.document.toDelta().toJson()).deepEquals([
      {'insert': 'Tracer un triangle\n'},
    ]);
    await _press(tester, 'Rétablir la dernière modification');
    check(controller.document.toDelta().toJson()).deepEquals(colored);
  });

  testWidgets('la palette personnalisée conserve la sélection et peut rétablir la couleur automatique', (tester) async {
    final q.QuillController controller = await _open(tester);
    await _press(tester, 'Afficher plus d’outils');
    await _press(tester, 'Couleur du texte');
    await tester.tap(find.text('Personnaliser'));
    await tester.pumpAndSettle();
    final Rect red = tester.getRect(find.byType(FSlider).first);
    await tester.tapAt(red.bottomRight - const Offset(34, 20));
    await tester.pumpAndSettle();
    final String preview = tester.widget<Text>(find.textContaining(RegExp(r'^#[A-F0-9]{6}$'))).data!;
    check(preview == '#235CAD').isFalse;
    await tester.tap(find.text('Choisir'));
    await tester.pumpAndSettle();
    check(controller.getSelectionStyle().attributes['color']?.value).equals(preview.toLowerCase());
    await _press(tester, 'Couleur du texte');
    await tester.tap(find.text('Couleur par défaut'));
    await tester.pumpAndSettle();
    check(controller.document.toDelta().toJson()).deepEquals([
      {'insert': 'Tracer un triangle\n'},
    ]);
  });

  testWidgets('retirer le style conserve les puces et le texte de la liste', (tester) async {
    final q.QuillController controller = await _open(tester);
    await _press(tester, 'Afficher plus d’outils');
    await _press(tester, 'Liste à puces');
    await _press(tester, 'Gras');
    await _press(tester, 'Effacer les styles du texte');
    check(controller.document.toDelta().toJson()).deepEquals([
      {'insert': 'Tracer un triangle'},
      {
        'insert': '\n',
        'attributes': {'list': 'bullet'},
      },
    ]);
  });

  testWidgets('une séance en lecture seule masque les commandes de mise en forme', (tester) async {
    await _open(tester, readOnly: true);
    check(find.byType(LessonFormatBar).evaluate()).isEmpty;
    check(find.byType(q.QuillEditor).evaluate()).isNotEmpty;
  });
}
