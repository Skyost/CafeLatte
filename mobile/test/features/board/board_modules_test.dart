import 'dart:math';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/board/presentation/board_page.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

/// Builds a notebook entry for the tests.
Entry entry(String id, Json data) => Entry(id: id, data: data, revision: 1, dirty: false, deleted: false, generation: 1, conflict: null);

void main() {
  test('les groupes sont équilibrés et suivent la liste comme sur le web', () {
    const roster = 'Ada\nBen\nCléo\nDan\nEva\nFlo\nGus';
    final List<List<String>> byCount = formGroups({'text': roster, 'groupBy': 'count', 'groupValue': 3}, Random(1));
    check(byCount.map((group) => group.length)).deepEquals([3, 2, 2]);
    check(byCount.expand((group) => group).toSet()).deepEquals(roster.split('\n').toSet());
    check(formGroups({'text': roster, 'groupBy': 'size', 'groupValue': 2}).map((group) => group.length)).deepEquals([2, 2, 2, 1]);
    check(
      currentGroups({
        'text': 'ada\nBen',
        'groups': [
          ['Ada', 'Cléo'],
          ['Dan'],
        ],
      }),
    ).deepEquals([
      ['ada'],
    ]);
    final ({List<String> steps, int current}) plan = stepList({'text': 'Lire\n\nChercher ', 'step': 9});
    check(plan.steps).deepEquals(['Lire', 'Chercher']);
    check(plan.current).equals(1);
  });

  test('le compte à rebours et la séance du jour suivent le calendrier local', () {
    final now = DateTime(2026, 11, 30, 10, 30);
    check(parseDay('2026-02-30')).isNull;
    check(formatDay(parseDay('2026-12-01')!)).equals('2026-12-01');
    check(daysUntil(DateTime(2026, 12, 1), now)).equals(1);
    check(daysUntil(DateTime(2026, 11, 20), now)).equals(-10);
    Entry lesson(String id, int hour, [Json extra = const {}]) => entry(id, {
      'kind': 'lesson',
      'title': id,
      'start': DateTime(2026, 11, 30, hour).toIso8601String(),
      'end': DateTime(2026, 11, 30, hour + 1).toIso8601String(),
      ...extra,
    });
    final List<Entry> entries = [
      lesson('fini', 8),
      lesson('annulé', 10, {'sourceStatus': 'cancelled'}),
      lesson('en cours', 10),
      lesson('ensuite', 14),
    ];
    check(lessonOfDay(entries, now)?.entry.id).equals('en cours');
    check(lessonOfDay(entries, DateTime(2026, 11, 30, 12))?.current).equals(false);
    check(lessonOfDay(entries, DateTime(2026, 11, 30, 16))).isNull;
  });

  testWidgets('les nouveaux modules se projettent et réagissent pendant la séance', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 2400);
    addTearDown(tester.view.reset);
    final Entry board = entry('board', {
      'kind': 'board',
      'title': 'Atelier triangles',
      'layout': {
        'columns': 2,
        'widgets': [
          {'id': 'w', 'type': 'stopwatch'},
          {'id': 'c', 'type': 'countdown', 'date': formatDay(DateTime.now().add(const Duration(days: 3))), 'text': 'le contrôle'},
          {'id': 's', 'type': 'steps', 'text': 'Lire\nChercher\nComparer'},
          {'id': 'l', 'type': 'lesson'},
          {'id': 'q', 'type': 'qr', 'url': 'https://www.geogebra.org/classic', 'text': 'GeoGebra'},
          {'id': 'g', 'type': 'groups', 'text': 'Ada\nBen\nCléo\nDan', 'groupBy': 'count', 'groupValue': 2},
        ],
      },
    });
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('fr', 'FR'),
          localizationsDelegates: FLocalizations.localizationsDelegates,
          supportedLocales: FLocalizations.supportedLocales,
          builder: (context, child) => LatteFrame(child: child),
          home: BoardPage(entry: board),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Projeter'));
    await tester.pumpAndSettle();
    check(tester.takeException()).isNull;
    check(find.text('3').evaluate().isNotEmpty).isTrue;
    check(find.text('jours avant le contrôle').evaluate().isNotEmpty).isTrue;
    check(find.text('Aucune autre séance aujourd’hui.').evaluate().isNotEmpty).isTrue;
    check(find.text('GeoGebra').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.text('Former les groupes'));
    await tester.pump();
    check(find.text('Groupe 2').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.bySemanticsLabel('Étape suivante'));
    await tester.pump();
    check(find.text('Étape 2 sur 3').evaluate().isNotEmpty).isTrue;
    await tester.tap(find.text('Démarrer'));
    await tester.pump(const Duration(seconds: 1));
    check(find.text('Pause').evaluate().isNotEmpty).isTrue;
    check(tester.takeException()).isNull;
  });
}
