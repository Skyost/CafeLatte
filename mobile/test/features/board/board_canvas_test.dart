import 'dart:convert';
import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/features/backup/data/notebook_archive.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/features/board/presentation/board_canvas.dart';
import 'package:cafe_latte/features/board/presentation/board_page.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

void main() {
  test('les rectangles du web survivent à la sauvegarde et restent dans les limites de l’écran', () {
    final List<Json> modules = [
      {'id': 'c', 'type': 'instruction', 'span': 2},
      {
        'id': 'h',
        'type': 'clock',
        'newRow': true,
        'frame': {'x': 250, 'y': 150, 'width': 320, 'height': 200},
      },
    ];
    placeModules(modules, 3);
    check(gridCells(modules, 3)).deepEquals([(row: 0, column: 0, span: 2), (row: 1, column: 0, span: 1)]);
    final Rect frame = boardFrame(modules.last);
    check(frame).equals(const Rect.fromLTWH(250, 150, 320, 200));
    check(adjustFrame(frame, const Offset(-900, 1000), resize: false)).deepEquals({'x': 0, 'y': 800, 'width': 320, 'height': 200});
    final Json layout = {'mode': 'free', 'columns': 3, 'widgets': modules};
    Uint8List archive() => Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': 'cafe-latte',
          'version': 1,
          'files': <String, dynamic>{},
          'items': [
            {
              'id': '01234567-89ab-4000-8000-000000000002',
              'data': {'kind': 'board', 'title': 'Atelier', 'layout': layout},
            },
          ],
        }),
      ),
    );
    check(NotebookArchive.read(archive()).items.single['data']['layout']).isA<Json>().deepEquals(layout);
    modules.last['frame']['x'] = 900;
    check(() => NotebookArchive.read(archive())).throws<FormatException>();
  });

  testWidgets('le glisser et le redimensionnement tactiles sont repris en projection', (tester) async {
    final List<Json> modules = [
      {'id': 'h', 'type': 'clock'},
    ];
    placeModules(modules, 2);
    Widget canvas({required bool edit}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 400,
          height: 300,
          child: StatefulBuilder(
            builder: (context, setState) => BoardCanvas(
              modules: modules,
              columns: 2,
              free: true,
              builder: (_) => const SizedBox.expand(key: ValueKey('content')),
              onPlace: edit ? (module, frame) => setState(() => module['frame'] = frame) : null,
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(canvas(edit: true));
    final Finder content = find.byKey(const ValueKey('content'));
    final Rect initial = tester.getRect(content);
    await tester.drag(find.byIcon(FLucideIcons.move), const Offset(60, 45));
    await tester.pump();
    final Rect moved = tester.getRect(content);
    check(moved.left).isGreaterThan(initial.left);
    check(moved.top).isGreaterThan(initial.top);
    await tester.drag(find.byIcon(FLucideIcons.scaling), const Offset(70, 35));
    await tester.pump();
    final Rect resized = tester.getRect(content);
    check(resized.width).isGreaterThan(moved.width);
    await tester.pumpWidget(canvas(edit: false));
    check(tester.getRect(content)).equals(resized);
    check(find.byIcon(FLucideIcons.move).evaluate().isEmpty).isTrue;
  });

  testWidgets('un écran du carnet se projette dans le compagnon avec son minuteur actif', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final Entry entry = Entry(
      id: 'board',
      data: {
        'kind': 'board',
        'title': 'Atelier fractions',
        'layout': {
          'mode': 'free',
          'columns': 3,
          'widgets': [
            {
              'id': 'instructions',
              'type': 'instruction',
              'text': 'Plier les bandes',
              'frame': {'x': 0, 'y': 0, 'width': 535, 'height': 1000},
            },
            {
              'id': 'timer',
              'type': 'timer',
              'minutes': 8,
              'frame': {'x': 555, 'y': 0, 'width': 445, 'height': 543},
            },
          ],
        },
      },
      revision: 1,
      dirty: false,
      deleted: false,
      generation: 1,
      conflict: null,
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('fr', 'FR'),
          localizationsDelegates: FLocalizations.localizationsDelegates,
          supportedLocales: FLocalizations.supportedLocales,
          builder: (context, child) => LatteFrame(child: child),
          home: BoardPage(entry: entry),
        ),
      ),
    );
    await tester.pumpAndSettle();
    check(tester.takeException()).isNull;
    await tester.tap(find.text('Projeter'));
    await tester.pumpAndSettle();
    check(tester.takeException()).isNull;
    check(find.text('Plier les bandes').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.text('Démarrer'));
    await tester.pump(const Duration(seconds: 1));
    check(find.text('Pause').evaluate().isNotEmpty).isTrue;
    check(tester.takeException()).isNull;
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
