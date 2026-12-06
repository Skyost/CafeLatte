import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/agenda/domain/preparation.dart';
import 'package:cafe_latte/features/agenda/domain/week_days.dart';
import 'package:cafe_latte/features/agenda/presentation/week_agenda.dart';
import 'package:checks/checks.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/finder_checks.dart';
import '../../support/local_app.dart';

/// A lesson with the same task ID as other lessons, as can happen after importing a notebook.
Json _lesson(DateTime start, String text, {String group = '5e 1'}) => {
  'kind': 'lesson',
  'title': 'Mathématiques',
  'content': 'Fractions',
  'group': group,
  'start': start.toIso8601String(),
  'todos': [
    {'id': 'preparation', 'text': text, 'done': false},
  ],
};

void main() {
  setUpAll(prepareLocalApp);

  test('les préparations suivent le début des séances et gardent leur ordre', () {
    final LocalTestWorkspace workspace = LocalTestWorkspace();
    addTearDown(workspace.store.db.close);
    final String scope = workspace.session!.scope;
    final DateTime monday = DateTime(2026, 12, 7);
    final DateTime tuesday = DateTime(2026, 12, 8);
    final Json morning = _lesson(monday, 'Découper');
    (morning['todos'] as List<dynamic>).add({'id': 'second', 'text': 'Distribuer', 'done': true});
    workspace.store
      ..edit(scope, 'afternoon', _lesson(DateTime(2026, 12, 7, 14), 'Projeter'), expectedGeneration: null)
      ..edit(scope, 'morning', morning, expectedGeneration: null)
      ..edit(scope, 'previous', {..._lesson(DateTime(2026, 12, 6), 'La veille'), 'end': tuesday.toIso8601String()}, expectedGeneration: null)
      ..edit(scope, 'following', _lesson(tuesday, 'Le lendemain'), expectedGeneration: null)
      ..edit(scope, 'cancelled', {...morning, 'sourceStatus': 'cancelled'}, expectedGeneration: null);
    final List<PreparationTask> tasks = preparationsBetween(workspace.entries, monday, tuesday);
    check(tasks.map((task) => task.text)).deepEquals(['Découper', 'Distribuer', 'Projeter']);
    check(tasks[1].done).isTrue;
  });

  test('la préparation du vendredi suit les colonnes visibles, y compris si seul le dimanche est occupé', () {
    final LocalTestWorkspace workspace = LocalTestWorkspace();
    addTearDown(workspace.store.db.close);
    final DateTime friday = DateTime(2026, 12, 4);
    check(nextAgendaDay(friday, workspace.entries, hideEmptyWeekends: false)).equals(DateTime(2026, 12, 5));
    check(nextAgendaDay(friday, workspace.entries, hideEmptyWeekends: true)).equals(DateTime(2026, 12, 7));
    workspace.store.edit(workspace.session!.scope, 'sunday', _lesson(DateTime(2027, 3, 7), 'Sortie'), expectedGeneration: null);
    check(nextAgendaDay(friday, workspace.entries, hideEmptyWeekends: true)).equals(DateTime(2026, 12, 6));
  });

  test('le samedi masqué avance au lundi ou au dimanche si cette colonne reste visible', () {
    final LocalTestWorkspace workspace = LocalTestWorkspace();
    addTearDown(workspace.store.db.close);
    final DateTime saturday = DateTime(2026, 12, 5);
    DateTime selectedDate() => firstVisibleAgendaDay(saturday, workspace.entries, hideEmptyWeekends: true);
    check(selectedDate()).equals(DateTime(2026, 12, 7));
    workspace.store.edit(workspace.session!.scope, 'sunday', _lesson(DateTime(2027, 3, 7), 'Sortie'), expectedGeneration: null);
    check(selectedDate()).equals(DateTime(2026, 12, 6));
    workspace.store.edit(workspace.session!.scope, 'saturday', _lesson(DateTime(2027, 3, 6), 'Visite'), expectedGeneration: null);
    check(selectedDate()).equals(saturday);
  });

  testWidgets(
    'le week-end masqué ouvre le lundi suivant et la navigation manuelle reste disponible',
    (tester) => withClock(Clock.fixed(DateTime(2026, 12, 6, 15)), () async {
      final LocalTestWorkspace workspace = LocalTestWorkspace();
      workspace.store
        ..setWeeklyAgenda(true)
        ..setHideEmptyWeekends(true);
      await pumpLocalApp(tester, workspace);
      DateTime selected() => tester.widget<WeekAgenda>(find.byType(WeekAgenda)).selected;
      check(selected()).equals(DateTime(2026, 12, 7));
      await tester.tap(find.bySemanticsLabel('Semaine précédente'));
      await tester.pumpAndSettle();
      check(selected()).equals(DateTime(2026, 11, 30));
      await tester.tap(find.text('Aujourd’hui'));
      await tester.pumpAndSettle();
      check(selected()).equals(DateTime(2026, 12, 7));
      await tester.tap(find.text('Jour').first);
      await tester.pumpAndSettle();
      check(find.text('Dimanche 6 décembre')).findsOne();
    }),
  );

  testWidgets('la préparation s’ouvre sous l’emploi du temps et se coche dans le carnet hors ligne', (tester) async {
    final LocalTestWorkspace workspace = LocalTestWorkspace();
    final String scope = workspace.session!.scope;
    final DateTime now = clock.now();
    final DateTime tomorrow = DateTime(now.year, now.month, now.day + 1, 8);
    workspace.store
      ..setWeeklyAgenda(true)
      ..setHolidayTerritory('off')
      ..edit(scope, 'today', _lesson(DateTime(now.year, now.month, now.day, 14), 'Sortir les compas'), expectedGeneration: null)
      ..edit(scope, 'figures', _lesson(tomorrow, 'Photocopier les figures'), expectedGeneration: null)
      ..edit(scope, 'room', _lesson(tomorrow.add(const Duration(hours: 2)), 'Réserver la salle informatique', group: '4D'), expectedGeneration: null)
      ..edit(scope, 'hidden', {..._lesson(tomorrow, 'Cours masqué'), 'hidden': true}, expectedGeneration: null);
    await pumpLocalApp(tester, workspace);
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    final Finder open = find.text('À préparer');
    await tester.scrollUntilVisible(open, 280, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    check(open.hitTestable()).findsOne();
    await tester.tap(open);
    await tester.pumpAndSettle();
    check(find.text('Sortir les compas')).findsNothing();
    await tester.tap(find.text('Cette semaine'));
    await tester.pumpAndSettle();
    check(find.text('Sortir les compas').hitTestable()).findsOne();
    await tester.tap(find.text('Demain'));
    await tester.pumpAndSettle();
    check(find.text('Sortir les compas')).findsNothing();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.pumpAndSettle();
    final Finder copies = find.text('Photocopier les figures');
    final Finder room = find.text('Réserver la salle informatique');
    check(room.hitTestable()).findsOne();
    check(find.text('5e 1 · 08:00')).findsOne();
    check(find.text('Cours masqué')).findsNothing();
    await tester.tap(copies);
    await tester.pumpAndSettle();
    check(copies).findsNothing();
    check(workspace.store.get(scope, 'figures')!.data['content']).equals('Fractions');
    expect(workspace.store.get(scope, 'figures')!.data['todos'], [
      {'id': 'preparation', 'text': 'Photocopier les figures', 'done': true},
    ]);
    await tester.tap(room);
    await tester.pumpAndSettle();
    check(find.text('Tout est prêt pour cette période.')).findsOne();
    await tester.tap(find.text('Tâches terminées (2)'));
    await tester.pumpAndSettle();
    await tester.tap(room);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Terminé'));
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    check(copies).findsNothing();
    check(room.hitTestable()).findsOne();
    await tester.tap(find.text('Cette semaine'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
