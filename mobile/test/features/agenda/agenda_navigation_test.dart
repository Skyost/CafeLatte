import 'package:cafe_latte/features/agenda/presentation/week_agenda.dart';
import 'package:cafe_latte/features/editor/presentation/entry_editor.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/presentation/notebook_split.dart';
import 'package:checks/checks.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/finder_checks.dart';
import '../../support/local_app.dart';

/// Two periods today and one tomorrow. The first is already under way.
LocalTestWorkspace _schedule() {
  final workspace = LocalTestWorkspace();
  workspace.store.setHolidayTerritory('off');
  for (final (day, hour, title) in [(10, 8, 'Calcul'), (10, 10, 'Géométrie'), (11, 9, 'Probabilités')]) {
    workspace.store.edit(workspace.session!.scope, title, {
      'kind': 'lesson',
      'title': title,
      'start': DateTime(2026, 3, day, hour).toIso8601String(),
      'content': 'Leçon de $title',
      if (hour == 8)
        'todos': [
          {'id': 'a', 'text': 'Distribuer', 'done': false},
          {'id': 'b', 'text': 'Imprimer', 'done': true},
        ],
    }, expectedGeneration: null);
  }
  return workspace;
}

void main() {
  setUpAll(prepareLocalApp);
  final time = Clock.fixed(DateTime(2026, 3, 10, 8, 15));

  testWidgets(
    'balayer le jour actualise les cours et les tâches restantes',
    (tester) => withClock(time, () async {
      await pumpLocalApp(tester, _schedule());
      check(find.text('En cours')).findsOne();
      check(find.text('À suivre')).findsOne();
      check(find.textContaining('1 tâche à préparer')).findsOne();
      await tester.drag(find.text('Calcul'), const Offset(-180, 0));
      await tester.pumpAndSettle();
      check(find.text('Probabilités')).findsOne();
      check(find.text('En cours')).findsNothing();
      check(find.text('À suivre')).findsNothing();
      await tester.drag(find.text('Probabilités'), const Offset(165, 0));
      await tester.pumpAndSettle();
      check(find.text('Calcul')).findsOne();
    }),
  );

  testWidgets(
    'la grille garde les dates en haut, la liste ouvre le jour choisi',
    (tester) => withClock(time, () async {
      final LocalTestWorkspace workspace = _schedule();
      workspace.store.setWeeklyAgenda(true);
      await pumpLocalApp(tester, workspace);
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      final Finder agenda = find.byType(CustomScrollView).first;
      final Finder today = find.bySemanticsLabel('Mardi 10 mars').first;
      check(find.byKey(const ValueKey('agenda-now'))).findsOne();
      await tester.drag(agenda, const Offset(0, -485));
      await tester.pumpAndSettle();
      check(tester.getTopLeft(today).dy).isCloseTo(tester.getTopLeft(agenda).dy, 1);
      check(today.hitTestable()).findsOne();
      await tester.drag(agenda, const Offset(0, 620));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Liste'));
      await tester.pumpAndSettle();
      check(find.byType(WeekAgenda)).findsNothing();
      check(find.text('Calcul')).findsOne();
      final Finder tomorrow = find.text('Mercredi 11 mars');
      await tester.scrollUntilVisible(tomorrow, 220, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(tomorrow);
      await tester.pumpAndSettle();
      check(find.text('Probabilités')).findsOne();
      check(find.text('Grille')).findsNothing();
    }),
  );

  testWidgets(
    'la tablette en paysage affiche la sélection avant d’ouvrir l’éditeur',
    (tester) => withClock(time, () async {
      await pumpLocalApp(tester, _schedule());
      tester.view.physicalSize = const Size(1024, 640);
      await tester.pumpAndSettle();
      check(find.byType(NotebookSplit)).findsOne();
      check(tester.widget<NotebookSplit>(find.byType(NotebookSplit)).entry.title).equals('Calcul');
      await tester.ensureVisible(find.text('Géométrie'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Géométrie'));
      await tester.pumpAndSettle();
      check(tester.widget<NotebookSplit>(find.byType(NotebookSplit)).entry.title).equals('Géométrie');
      check(find.byType(EntryEditor)).findsNothing();
      await tester.tap(find.text('Modifier la fiche'));
      await tester.pumpAndSettle();
      check(find.byType(EntryEditor)).findsOne();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(900, 900);
      await tester.pumpAndSettle();
      check(find.byType(NotebookSplit)).findsNothing();
    }),
  );

  testWidgets('sur tablette, les listes du pense-bête et des séances pilotent chacune leur aperçu', (tester) async {
    final workspace = LocalTestWorkspace();
    for (final String kind in ['note', 'course']) {
      for (final String title in ['Modèle', 'Séquence']) {
        final String id = '$kind-$title';
        workspace.store.edit(workspace.session!.scope, id, {'kind': kind, 'title': title, 'content': 'Texte de $id'}, expectedGeneration: null);
      }
    }
    await pumpLocalApp(tester, workspace);
    tester.view.physicalSize = const Size(1024, 640);
    await tester.pumpAndSettle();
    for (final (label, kind) in [('Pense-bête', 'note'), ('Séances', 'course')]) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      final Finder row = find.text('Séquence');
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      check(tester.widget<NotebookSplit>(find.byType(NotebookSplit)).entry.id).equals('$kind-Séquence');
      check(find.text('Modifier la fiche')).findsOne();
    }
  });

  testWidgets('toucher le bord de la case du pense-bête coche la tâche sans ouvrir la fiche', (tester) async {
    final workspace = LocalTestWorkspace();
    workspace.store.edit(workspace.session!.scope, 'task', {'kind': 'task', 'title': 'Acheter des compas'}, expectedGeneration: null);
    await pumpLocalApp(tester, workspace);
    await tester.tap(find.text('Pense-bête'));
    await tester.pumpAndSettle();
    for (final bool completed in [true, false]) {
      final Offset center = tester.getCenter(find.byType(FCheckbox));
      await tester.tapAt(center + (completed ? const Offset(22, 22) : const Offset(-22, -22)));
      await tester.pumpAndSettle();
      check(find.byType(EntryEditor)).findsNothing();
      check(workspace.entries.single.data['done']).equals(completed);
    }
    await tester.tap(find.text('Acheter des compas'));
    await tester.pumpAndSettle();
    check(find.byType(EntryEditor)).findsOne();
  });

  testWidgets('un lien trouvé s’ouvre directement et conserve la recherche', (tester) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
    final urls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') {
        urls.add(call.arguments['url'] as String);
      }
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final workspace = LocalTestWorkspace();
    const url = 'https://example.org/cours';
    workspace.store.edit(workspace.session!.scope, 'link', {'kind': 'link', 'title': 'Manuel de maths', 'url': url}, expectedGeneration: null);
    await pumpLocalApp(tester, workspace);
    await tester.tap(find.bySemanticsLabel('Rechercher').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'manuel');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FTile, 'Manuel de maths'));
    await tester.pumpAndSettle();
    check(urls).deepEquals([url]);
    check(find.text('manuel')).findsOne();
  });

  testWidgets(
    'la semaine commence par une date entière et garde la classe dans un créneau partagé',
    (tester) => withClock(Clock.fixed(DateTime(2026, 12, 15, 8, 15)), () async {
      final LocalTestWorkspace workspace = LocalTestWorkspace();
      final String scope = workspace.session!.scope;
      final DateTime start = DateTime(2026, 12, 16, 8);
      workspace.store
        ..setHolidayTerritory('off')
        ..setWeeklyAgenda(true)
        ..edit(scope, 'task', {'kind': 'task', 'title': 'Copies', 'start': start.toIso8601String()}, expectedGeneration: null)
        ..edit(scope, 'lesson', {
          'kind': 'lesson',
          'title': 'Calcul',
          'group': '5e A',
          'location': 'Salle 104',
          'start': start.toIso8601String(),
          'end': start.add(const Duration(minutes: 55)).toIso8601String(),
        }, expectedGeneration: null);
      await pumpLocalApp(tester, workspace);
      tester.view.physicalSize = const Size(360, 760);
      await tester.pumpAndSettle();
      final Finder monday = find.bySemanticsLabel('Lundi 14 décembre').first;
      final Finder tuesday = find.bySemanticsLabel('Mardi 15 décembre').first;
      check(tester.getTopLeft(monday).dx).isCloseTo(tester.getTopLeft(find.byType(WeekAgenda)).dx + 40, 1);
      check(tuesday.hitTestable()).findsOne();
      final double firstDayLeft = tester.getTopLeft(monday).dx;
      await tester.drag(tuesday, const Offset(-114, 0));
      await tester.pumpAndSettle();
      check(tester.getTopLeft(tuesday).dx).isCloseTo(firstDayLeft, 1);
      await tester.drag(tuesday, const Offset(110, 0));
      await tester.pumpAndSettle();
      check(tester.getTopLeft(monday).dx).isCloseTo(firstDayLeft, 1);
      check(find.text('Copies')).findsOne();
      check(find.text('5e A')).findsOne();
      check(find.text('08:00 – 08:55')).findsNothing();
      check(find.text('08:00')).findsNothing();
      check(find.bySemanticsLabel(RegExp('Calcul.*08:00 – 08:55.*Salle 104'))).findsOne();
      check(tester.takeException()).isNull;
    }),
  );

  testWidgets(
    'grand texte sur petit écran : le sélecteur reste compact et le premier cours visible',
    (tester) => withClock(time, () async {
      await pumpLocalApp(tester, _schedule());
      tester.view.physicalSize = const Size(320, 680);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      check(find.text('Mardi 10')).findsOne();
      check(find.text('08:00').hitTestable()).findsOne();
      check(tester.getSize(find.bySemanticsLabel('Rechercher').first).shortestSide).isGreaterOrEqual(44);
      await tester.tap(find.text('Jour').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semaine').last);
      await tester.pumpAndSettle();
      check(find.byType(WeekAgenda)).findsOne();
      check(tester.takeException()).isNull;
    }),
  );

  testWidgets(
    'seule une session expirée demande une reconnexion, les modifications en attente sont explicites',
    (tester) => withClock(time, () async {
      int status = 503;
      final MockClient client = MockClient((request) async {
        if (status != 200) {
          return http.Response('{}', status);
        }
        return http.Response('{"items":[],"item":{"revision":1},"status":"disabled"}', 200);
      });
      addTearDown(client.close);
      const Session session = Session(origin: 'https://cafe.example', email: 'prof@example.test', token: 'test');
      final LocalTestWorkspace workspace = LocalTestWorkspace(api: AgendaApi(client: client))..session = session;
      workspace.store
        ..recordSync(session.scope)
        ..edit(session.scope, 'a', {'kind': 'task', 'title': 'Imprimer'}, expectedGeneration: null);
      await pumpLocalApp(tester, workspace);
      await workspace.sync();
      await tester.pumpAndSettle();
      check(find.textContaining('1 modification en attente.')).findsOne();
      check(find.textContaining('Dernière synchronisation réussie à 08:15')).findsOne();
      check(find.textContaining('Carnet synchronisé à')).findsNothing();
      await tester.tap(find.text('Synchronisation').first);
      await tester.pumpAndSettle();
      final Finder reconnect = find.text('Se reconnecter au serveur');
      check(reconnect).findsNothing();
      status = 401;
      await workspace.sync();
      await tester.pumpAndSettle();
      check(reconnect).findsOne();
      status = 200;
      await workspace.sync();
      await tester.pumpAndSettle();
      check(reconnect).findsNothing();
      check(workspace.pending).equals(0);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      check(find.text('Carnet synchronisé à 08:15')).findsOne();
    }),
  );

  testWidgets(
    'tirer l’agenda connecté actualise le carnet et date la synchronisation du seul compte actif',
    (tester) => withClock(time, () async {
      final paths = <String>[];
      final client = MockClient((request) async {
        paths.add(request.url.path);
        return http.Response('{"items":[],"status":"disabled","connected":false}', 200);
      });
      addTearDown(client.close);
      const session = Session(origin: 'https://cafe.example', email: 'prof@example.test', token: 'test');
      final workspace = LocalTestWorkspace(api: AgendaApi(client: client))..session = session;
      await pumpLocalApp(tester, workspace);
      paths.clear();
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 390));
      await tester.pumpAndSettle();
      check(paths.any((path) => path.endsWith('/integrations/pronote'))).isTrue;
      check(find.text('Carnet synchronisé à 08:15')).findsOne();
      check(workspace.store.lastSync(session.scope)).equals(clock.now());
      check(workspace.store.lastSync('other')).isNull;
      workspace.store.eraseNotebook(session.scope);
      check(workspace.store.lastSync(session.scope)).isNull;
    }),
  );
}
