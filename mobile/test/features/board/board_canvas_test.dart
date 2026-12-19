import 'dart:convert';
import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/features/backup/data/notebook_archive.dart';
import 'package:cafe_latte/features/board/data/board_photo.dart';
import 'package:cafe_latte/features/board/domain/board_draw.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/board/presentation/board_background.dart';
import 'package:cafe_latte/features/board/presentation/board_canvas.dart';
import 'package:cafe_latte/features/board/presentation/board_page.dart';
import 'package:cafe_latte/features/board/presentation/board_projection.dart';
import 'package:cafe_latte/features/board/presentation/board_timer_dial.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

void main() {
  test('le tirage conserve les entrées déjà tirées après une modification de liste', () {
    const roster = ' Sauge\nINDIGO\nsauge\n\nOcre';
    List<String> history = [];
    for (int i = 0; i < 4; i++) {
      history = drawNext(drawRound(roster, history));
    }
    check(history.length).equals(3);
    check(history.toSet()).deepEquals({'Sauge', 'INDIGO', 'Ocre'});
    final DrawRound edited = drawRound('indigo\nBleu', history);
    check(edited.selected).deepEquals(['indigo']);
    check(edited.remaining).deepEquals(['Bleu']);
  });

  testWidgets('le carnet local peut charger la sélection du Met sans serveur', (tester) async {
    final BoardPhoto photo = await fetchBoardPhoto('met', '');
    check(Uri.parse(photo.url).host).equals('images.metmuseum.org');
    check(photo.credit.startsWith('The Met · ')).isTrue;
  });

  testWidgets('la collection de Cleveland est disponible dans le carnet local', (tester) async {
    final BoardPhoto photo = await fetchBoardPhoto('cleveland', '');
    check(Uri.parse(photo.url).host).equals('openaccess-cdn.clevelandart.org');
    check(photo.credit.startsWith('Cleveland Museum of Art · ')).isTrue;
  });

  testWidgets('afficher l’image entière utilise la même photo pour flouter les marges', (tester) async {
    final image = MemoryImage(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Wl6zJ0AAAAASUVORK5CYII='));
    Future<void> render(BoxFit fit) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: BoardPhotoSurface(image: image, fit: fit, tint: const Color(0x66203930)),
      ),
    );

    await render(BoxFit.cover);
    check(tester.widget<Image>(find.byType(Image)).fit).equals(BoxFit.cover);
    await render(BoxFit.contain);
    check(tester.widgetList<Image>(find.byType(Image)).map((item) => item.fit)).deepEquals([BoxFit.cover, BoxFit.contain]);
    check(tester.widgetList<Image>(find.byType(Image)).every((item) => item.image == image)).isTrue;
    check(find.byType(ImageFiltered).evaluate().length).equals(1);
  });

  test('les bords et centres sont magnétiques à six pixels pendant le placement', () {
    const Rect start = Rect.fromLTWH(100, 120, 200, 240);
    const Size area = Size(1000, 500);
    final BoardTargets targets = alignmentTargets([const Rect.fromLTWH(620, 700, 120, 160)]);
    final BoardPlacement move = snapFrame(start, const Offset(296, 251), area, targets, resize: false);
    check(move.guides).equals((x: 500.0, y: 500.0));
    check(move.frame).deepEquals({'x': 400, 'y': 380, 'width': 200, 'height': 240});
    final BoardPlacement resize = snapFrame(start, const Offset(315, 338), area, targets, resize: true);
    check(resize.guides).equals((x: 620.0, y: 700.0));
    check(resize.frame).deepEquals({'x': 100, 'y': 120, 'width': 520, 'height': 580});
  });

  test('les rectangles du web survivent à la sauvegarde et restent dans les limites de l’écran', () {
    final List<BoardModule> modules = [
      BoardModule({'id': 'c', 'type': 'instruction', 'span': 2}),
      BoardModule({
        'id': 'h',
        'type': 'clock',
        'showSeconds': true,
        'newRow': true,
        'frame': {'x': 250, 'y': 150, 'width': 320, 'height': 200},
      }),
    ];
    placeModules(modules, 3);
    check(gridCells(modules, 3)).deepEquals([(row: 0, column: 0, span: 2), (row: 1, column: 0, span: 1)]);
    final Rect frame = boardFrame(modules.last);
    check(frame).equals(const Rect.fromLTWH(250, 150, 320, 200));
    check(adjustFrame(frame, const Offset(-900, 1000), resize: false)).deepEquals({'x': 0, 'y': 800, 'width': 320, 'height': 200});
    final Json layout = {
      'mode': 'free',
      'columns': 3,
      'background': 'cleveland',
      'cardOpacity': 65,
      'showModuleTitles': false,
      'snap': false,
      'widgets': [
        ...modules,
        {'id': 'v', 'type': 'voice', 'voice': 'whisper'},
        {
          'id': 'd',
          'type': 'draw',
          'text': 'Indigo',
          'drawn': ['Indigo'],
        },
        {'id': 'q', 'type': 'qr', 'url': 'https://example.org/', 'text': 'Ressource'},
        {'id': 'r', 'type': 'countdown', 'date': '2027-02-28', 'text': 'le contrôle'},
        {'id': 's', 'type': 'steps', 'text': 'Lire\nChercher', 'step': 1},
        {
          'id': 'g',
          'type': 'groups',
          'text': 'Ada\nBen',
          'groupBy': 'size',
          'groupValue': 2,
          'groups': [
            ['Ada', 'Ben'],
          ],
        },
        {'id': 'w', 'type': 'stopwatch'},
        {'id': 'a', 'type': 'analog', 'showSeconds': true},
        {'id': 'l', 'type': 'lesson'},
      ],
    };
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
    layout['backgroundFit'] = 'stretch';
    check(() => NotebookArchive.read(archive())).throws<FormatException>();
    layout['backgroundFit'] = 'contain';
    check(NotebookArchive.read(archive()).items.single['data']['layout']).isA<Json>().deepEquals(layout);
    layout['showModuleTitles'] = 'false';
    check(() => NotebookArchive.read(archive())).throws<FormatException>();
    layout['showModuleTitles'] = false;
    layout['cardOpacity'] = 101;
    check(() => NotebookArchive.read(archive())).throws<FormatException>();
    layout['cardOpacity'] = 65;
    modules.last['showSeconds'] = 'true';
    check(() => NotebookArchive.read(archive())).throws<FormatException>();
    modules.last['showSeconds'] = true;
    (layout['widgets'] as List)[6]['date'] = '2027-02-30';
    check(() => NotebookArchive.read(archive())).throws<FormatException>();
    (layout['widgets'] as List)[6]['date'] = '2027-02-28';
    modules.last['frame']['x'] = 900;
    check(() => NotebookArchive.read(archive())).throws<FormatException>();
  });

  testWidgets('le glisser et le redimensionnement tactiles sont repris en projection', (tester) async {
    final List<BoardModule> modules = [
      BoardModule({'id': 'h', 'type': 'clock'}),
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
              selected: edit ? modules.first : null,
              onPlace: edit ? (module, frame) => setState(() => module['frame'] = frame) : null,
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(canvas(edit: true));
    final Finder content = find.byKey(const ValueKey('content'));
    final Rect initial = tester.getRect(content);
    await tester.drag(content, const Offset(60, 45), warnIfMissed: false);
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
    check(find.byIcon(FLucideIcons.scaling).evaluate().isEmpty).isTrue;
  });

  for (final bool free in [false, true]) {
    testWidgets('projection en ${free ? 'placement libre' : 'grille'} : consigne et commandes accessibles après rotation', (tester) async {
      final List<BoardModule> modules = [
        BoardModule({'id': 'instruction', 'type': 'instruction', 'text': 'Ranger les fractions', 'span': 2}),
        BoardModule({'id': 'timer', 'type': 'timer', 'minutes': 12}),
        BoardModule({'id': 'steps', 'type': 'steps', 'text': 'Lire\nChercher seul\nComparer\nPrésenter', 'step': 1}),
      ];
      placeModules(modules, 2);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(420, 912);
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 22);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fr', 'FR'),
          localizationsDelegates: FLocalizations.localizationsDelegates,
          supportedLocales: FLocalizations.supportedLocales,
          builder: (context, child) => LatteFrame(child: child),
          home: BoardProjection(
            title: 'Fractions',
            modules: modules,
            layout: BoardLayout(free: free),
            origin: '',
          ),
        ),
      );
      for (final Size size in [const Size(420, 912), const Size(912, 420), const Size(320, 680)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        check(find.text('Ranger les fractions').hitTestable().evaluate()).isNotEmpty;
        for (final String action in ['Démarrer', 'Étape suivante', 'Étape précédente']) {
          final Finder button = find.bySemanticsLabel(action).first;
          final Rect rect = tester.getRect(button);
          check(rect.shortestSide.round()).isGreaterOrEqual(44);
          check(rect.bottom).isLessOrEqual(size.height - 22);
          check(button.hitTestable().evaluate()).isNotEmpty;
        }
        check(tester.takeException()).isNull;
      }
      await tester.tap(find.bySemanticsLabel('Étape suivante').first);
      await tester.pump();
      check(find.text('Comparer').evaluate()).isNotEmpty;
      await tester.tap(find.bySemanticsLabel('Démarrer').first);
      await tester.pumpAndSettle();
      check(find.bySemanticsLabel('Pause').evaluate()).isNotEmpty;
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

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
              'minutes': 0,
              'seconds': 30,
              'frame': {'x': 555, 'y': 0, 'width': 445, 'height': 543},
            },
            {
              'id': 'v',
              'type': 'voice',
              'frame': {'x': 545, 'y': 545, 'width': 455, 'height': 215},
            },
            {
              'id': 'd',
              'type': 'draw',
              'text': 'Indigo',
              'frame': {'x': 545, 'y': 766, 'width': 455, 'height': 230},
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
          home: BoardPage(entry: entry, onOpenLesson: (_) async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    check(tester.takeException()).isNull;
    // The modules are arranged on a page of their own, where the fine controls act on the selected one.
    check(find.byIcon(FLucideIcons.scaling).evaluate()).isEmpty;
    await tester.tap(find.text('Disposer les modules'));
    await tester.pumpAndSettle();
    check(find.byIcon(FLucideIcons.scaling).evaluate().length).equals(1);
    final Rect before = tester.getRect(find.byIcon(FLucideIcons.scaling));
    await tester.tap(find.bySemanticsLabel('Moins large'));
    await tester.pumpAndSettle();
    check(tester.getRect(find.byIcon(FLucideIcons.scaling)).left).isLessThan(before.left);
    await tester.tap(find.bySemanticsLabel('Plus large'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminé'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Projeter'));
    await tester.pumpAndSettle();
    check(tester.takeException()).isNull;
    check(find.text('Plier les bandes').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.bySemanticsLabel(RegExp('Régler le minuteur')).first);
    await tester.pumpAndSettle();
    int displayedSeconds() => tester.widget<BoardTimerDial>(find.byType(BoardTimerDial)).seconds;
    check(displayedSeconds()).equals(30);
    await tester.tap(find.bySemanticsLabel('Ajouter 10 secondes'));
    await tester.pump();
    check(displayedSeconds()).equals(40);
    await tester.tap(find.bySemanticsLabel('Ajouter 1 minute'));
    await tester.pump();
    check(displayedSeconds()).equals(100);
    await tester.tap(find.bySemanticsLabel('Retirer 1 seconde'));
    await tester.pump();
    check(displayedSeconds()).equals(99);
    await tester.tap(find.bySemanticsLabel('Retirer 10 minutes'));
    await tester.pump();
    check(displayedSeconds()).equals(0);
    await tester.tap(find.bySemanticsLabel('Ajouter 10 minutes'));
    await tester.pump();
    check(displayedSeconds()).equals(600);
    await tester.tap(find.text('Démarrer'));
    await tester.pump(const Duration(seconds: 1));
    check(find.text('Pause').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.bySemanticsLabel('Terminé').first);
    await tester.pumpAndSettle();
    check(find.bySemanticsLabel('Pause').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.byIcon(FLucideIcons.messageCircle));
    await tester.pump();
    check(find.text('Chuchotement').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.text('Tirer au sort'));
    await tester.pump();
    check(find.text('Indigo').evaluate().isNotEmpty).isTrue;
    check(find.text('Tour terminé').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.text('Nouveau tour'));
    await tester.pumpAndSettle();
    check(find.text('À qui le tour ?').evaluate().isNotEmpty).isTrue;
    check(tester.takeException()).isNull;
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
