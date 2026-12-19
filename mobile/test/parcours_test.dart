import 'dart:convert';
import 'dart:io';

import 'package:cafe_latte/app.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/agenda/presentation/week_agenda.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_document.dart';
import 'package:cafe_latte/features/journal/data/journal_conflict.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/reminders/data/reminders.dart';
import 'package:cafe_latte/features/school/data/teacher_qr.dart';
import 'package:checks/checks.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import 'support/finder_checks.dart';
import 'support/silent_reminders.dart';

class LocalWorkspace extends Workspace {
  LocalWorkspace() : super(reminders: SilentReminderScheduler()) {
    store = AgendaStore(db: sqlite3.openInMemory());
    session = const Session.local();
    ready = true;
  }
  @override
  Future<void> initialize() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'le lecteur QR ne transmet que les données d’un espace professeur HTTPS',
    () {
      String sample(String url) => '{"url":"$url","login":"essai","jeton":"exemple","autre":true}';
      const base = 'https://college.example/pronote/';
      check(parseTeacherQr(sample('${base}mobile.professeur.html')).keys).unorderedEquals(['url', 'login', 'jeton']);
      for (final address in [
        '${base}eleve.html',
        '${base}professeur.html?session=exemple',
        'https://college.example:9000/pronote/professeur.html',
        'http://college.example/pronote/professeur.html',
      ]) {
        check(() => parseTeacherQr(sample(address))).throws<FormatException>();
      }
    },
  );
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    // The app's own typefaces, so that layouts are measured as on a phone.
    await (FontLoader(
      'DM Sans',
    )..addFont(rootBundle.load('assets/fonts/DMSans-Regular.ttf'))).load();
    await (FontLoader(
      'DM Serif Text',
    )..addFont(rootBundle.load('assets/fonts/DMSerifText-Regular.ttf'))).load();
  });
  testWidgets('la semaine garde ses repères hors ligne et place le choix de week-end sous les jours', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 1800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final w = LocalWorkspace();
    addTearDown(w.store.db.close);
    final DateTime now = clock.now();
    // With both weekend columns hidden, the visible week contains the next (or current) Friday.
    final DateTime friday = DateTime(now.year, now.month, now.day + (DateTime.friday - now.weekday) % 7);
    final DateTime saturday = DateTime(friday.year, friday.month, friday.day + 1);
    w.store
      ..setWeeklyAgenda(true)
      ..setHolidayZone('Zone B')
      ..cacheCalendar('public.metropole', {friday.toIso8601String().substring(0, 10): 'Fête du test'})
      ..cacheCalendar('school.Zone B', {
        'results': [
          {'description': 'Vacances du test', 'start_date': friday.toIso8601String(), 'end_date': saturday.toIso8601String()},
        ],
      });
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => w)], child: const LatteApp()));
    await tester.pumpAndSettle();
    final Finder option = find.text('Masquer les jours de week-end libres toute l’année');
    check(tester.getTopLeft(option).dy).isGreaterOrEqual(tester.getBottomLeft(find.byType(WeekAgenda)).dy);
    check(tester.widget<WeekAgenda>(find.byType(WeekAgenda)).days.length).equals(7);
    await tester.tap(option);
    await tester.pumpAndSettle();
    check(w.store.hideEmptyWeekends).isTrue;
    check(tester.widget<WeekAgenda>(find.byType(WeekAgenda)).days.length).equals(5);
    const label = 'Vacances du test — Jour férié · Fête du test';
    final Finder badge = find.widgetWithText(AgendaHolidayBadge, label);
    check(tester.widget<AgendaHolidayBadge>(badge).holiday.vacation).isTrue;
    await tester.ensureVisible(badge);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    check(find.byType(WeekAgenda)).findsNothing();
    check(badge).findsOne();
    check(find.bySemanticsLabel(RegExp('vendredi.*Vacances du test.*Fête du test', caseSensitive: false))).findsOne();
  });
  testWidgets('le calendrier scolaire se règle depuis les paramètres et met à jour l’agenda', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final w = LocalWorkspace();
    addTearDown(w.store.db.close);
    final DateTime now = DateTime.now();
    w.store
      ..setHolidayTerritory('off')
      ..cacheCalendar('school.Zone B', {
        'results': [
          {'description': 'Vacances du test', 'start_date': DateTime(now.year, now.month, now.day).toIso8601String(), 'end_date': DateTime(now.year, now.month, now.day + 1).toIso8601String()},
        ],
      });
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => w)], child: const LatteApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Paramètres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agenda et calendriers'));
    await tester.pumpAndSettle();
    check(find.text('Calendrier scolaire')).findsOne();
    final Finder off = find.text('Ne pas afficher').first;
    await tester.ensureVisible(off);
    await tester.pumpAndSettle();
    await tester.tap(off);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zone B').last);
    await tester.pumpAndSettle();
    check(w.store.holidayZone).equals('Zone B');
    check(find.text('Zone B')).findsOne();
    await tester.tap(find.bySemanticsLabel('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Retour'));
    await tester.pumpAndSettle();
    check(find.text('Vacances du test')).findsOne();
    check(find.text('Calendrier scolaire')).findsNothing();
  });
  for (final coldStart in [true, false]) {
    testWidgets(
      'un rappel ouvre la fiche du bon carnet (démarrage à froid : $coldStart)',
      (tester) async {
        final w = LocalWorkspace();
        addTearDown(w.store.db.close);
        final String scope = w.session!.scope;
        w.store.edit(scope, 'conseil', {
          'kind': coldStart ? 'council' : 'meeting',
          'title': 'Conseil de contrôle',
          'start': '2026-12-02T17:00:00Z',
          'end': '2026-12-02T18:00:00Z',
        }, expectedGeneration: null);
        final ({String id, String scope}) target = (scope: scope, id: 'conseil');
        if (coldStart) {
          w.reminders.reminders.opened.value = target;
        }
        await tester.pumpWidget(
          ProviderScope(
            overrides: [workspaceProvider.overrideWith((_) => w)],
            child: const LatteApp(),
          ),
        );
        await tester.pumpAndSettle();
        if (!coldStart) {
          w.reminders.reminders.opened.value = (scope: 'autre', id: 'conseil');
          await tester.pumpAndSettle();
          check(find.byType(EditableText)).findsNothing();
          w.reminders.reminders.opened.value = target;
          await tester.pumpAndSettle();
        }
        check(tester.widgetList<EditableText>(find.byType(EditableText)).map((field) => field.controller.text)).contains('Conseil de contrôle');
        check(find.text('Événement')).findsOne();
        check(w.reminders.reminders.opened.value).isNull;
      },
    );
  }

  test('les anciens rappels retrouvent leur fiche, les données illisibles sont ignorées', () {
    check(reminderTarget('["local","fiche","titre","date",0]')).equals((
      scope: 'local',
      id: 'fiche',
    ));
    for (final String? payload in [null, '', '{}', '[]', '["local",3]']) {
      check(reminderTarget(payload)).isNull;
    }
  });
  testWidgets('le téléphone permet de récupérer le texte et de supprimer seulement la copie annuelle', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final LocalWorkspace workspace = LocalWorkspace();
    addTearDown(workspace.store.db.close);
    final String scope = workspace.session!.scope;
    workspace.store
      ..edit(scope, 'lesson', {
        'kind': 'lesson',
        'title': 'Mathématiques',
        'lessonTitle': 'Triangles',
        'content': 'Tracer une hauteur.',
        'homework': 'Exercice 2',
      }, expectedGeneration: null)
      ..receive(scope, {
        'id': 'lesson',
        'revision': 2,
        'deleted': true,
        'data': {'kind': 'note', 'title': 'Fiche effacée', 'annualReset': true},
      });
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = call.arguments['text'] as String;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => workspace)], child: const LatteApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Modifications à récupérer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copier le texte'));
    await tester.pumpAndSettle();
    check(copied).equals('Mathématiques\nTriangles\nTracer une hauteur.\nExercice 2');
    await tester.tap(find.text('Supprimer la copie'));
    await tester.pumpAndSettle();
    check(workspace.hasAnnualCopies).isTrue;
    await tester.tap(find.text('Supprimer la copie').last);
    await tester.pumpAndSettle();
    check(workspace.hasAnnualCopies).isFalse;
    check(workspace.store.get(scope, 'lesson')!.deleted).isTrue;
  });
  testWidgets('à 320 pixels les vues restent sur une ligne et la création libère la grille', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final LocalWorkspace workspace = LocalWorkspace();
    addTearDown(workspace.store.db.close);
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => workspace)], child: const LatteApp()));
    await tester.pumpAndSettle();
    final double height = tester.getSize(find.text('Jour')).height;
    for (final choice in ['Semaine', 'Historique']) {
      check(tester.getSize(find.text(choice)).height).equals(height);
    }
    await tester.tap(find.text('Semaine'));
    await tester.pumpAndSettle();
    final Finder add = find.bySemanticsLabel('Ajouter').first;
    check(tester.getBottomLeft(add).dy).isLessThan(tester.getTopLeft(find.byType(WeekAgenda)).dy);
    await tester.tap(add);
    await tester.pumpAndSettle();
    check(find.text('Répétition')).findsOne();
  });
  testWidgets('les options de l’agenda restent accessibles sur un écran étroit avec le texte doublé', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final LocalWorkspace workspace = LocalWorkspace();
    addTearDown(workspace.store.db.close);
    workspace.store.edit(const Session.local().scope, 'lesson', {
      'kind': 'lesson',
      'title': 'Mathématiques',
      'group': '6e A',
      'start': DateTime.now().toIso8601String(),
    }, expectedGeneration: null);
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => workspace)], child: const LatteApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jour'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Historique').last);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Options de l’agenda'));
    await tester.pumpAndSettle();
    check(find.text('Exporter en PDF')).findsNothing();
    check(find.text('Synchroniser')).findsNothing();
    await tester.tap(find.text('Filtres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toutes les classes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('6e A').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voir l’agenda'));
    await tester.pumpAndSettle();
    check(find.text('Filtres · 6e A')).findsOne();
    check(tester.takeException()).isNull;
  });

  testWidgets('le menu de l’agenda mobile révèle les cours masqués par une règle synchronisée', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final w = LocalWorkspace();
    addTearDown(w.store.db.close);
    final String scope = w.session!.scope;
    const String title = 'Collège Létot - Bayeux';
    const String school = 'https://ecole.example/pronote/professeur.html';
    w.store.receive(scope, {
      'id': '5c6f0453-c970-8a60-b451-65a7fbcfc7b7',
      'revision': 1,
      'deleted': false,
      'data': {'kind': 'lessonVisibility', 'title': title, 'visibilitySchool': school},
    });
    w.store.edit(scope, 'cours', {'kind': 'lesson', 'title': title, 'schoolPortal': school, 'start': DateTime.now().toUtc().toIso8601String()}, expectedGeneration: null);
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => w)], child: const LatteApp()));
    await tester.pumpAndSettle();
    check(find.text(title)).findsNothing();
    await tester.tap(find.bySemanticsLabel('Options de l’agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Afficher les cours masqués'));
    await tester.pumpAndSettle();
    check(find.text(title)).findsOne();
    await tester.tap(find.bySemanticsLabel('Options de l’agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cacher les cours masqués'));
    await tester.pumpAndSettle();
    check(find.text(title)).findsNothing();
  });
  testWidgets('un événement personnel se crée avec un seul choix de type', (
    tester,
  ) async {
    final w = LocalWorkspace();
    addTearDown(w.store.db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [workspaceProvider.overrideWith((_) => w)],
        child: const LatteApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Ajouter').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cours').first);
    await tester.pumpAndSettle();
    check(find.text('Réunion')).findsNothing();
    check(find.text('Conseil de classe')).findsNothing();
    await tester.tap(find.text('Événement'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(FTextFormField, 'Titre'),
      'RDV parents',
    );
    final Finder save = find.text('Enregistrer');
    tester.testTextInput.hide();
    await tester.scrollUntilVisible(
      save,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    check(w.entries.single.kind).equals('meeting');
    check(w.entries.single.agendaKind).equals('Événement');
    check(find.text('RDV parents')).findsOne();
  });
  testWidgets(
    'un cours répété chaque semaine crée la série, puis se supprime et revient',
    (
      tester,
    ) async {
      final w = LocalWorkspace();
      addTearDown(w.store.db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => w)],
          child: const LatteApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Ajouter').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(FTextFormField, 'Titre'),
        'Mathématiques',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      final Finder repetition = find.ancestor(
        of: find.text('Une seule fois'),
        matching: find.byWidgetPredicate((w) => w is FSelect<int>),
      );
      await tester.scrollUntilVisible(
        find.text('Une seule fois'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(repetition);
      await tester.pumpAndSettle();
      await tester.tap(repetition);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chaque semaine').last);
      await tester.pumpAndSettle();
      check(find.textContaining('Indiquez votre zone')).findsOne();
      final Finder save = find.text('Enregistrer');
      await tester.scrollUntilVisible(
        save,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      final List<Entry> series = w.entries.where((e) => e.title == 'Mathématiques').toList();
      check(series.length).isGreaterThan(1);
      final List<DateTime> starts = series.map((e) => e.start!).toList()..sort();
      check(starts[1].difference(starts[0]).inDays).equals(7);
      check(starts.every((d) => d.hour == starts.first.hour)).isTrue;

      await tester.tap(find.text('Mathématiques').first);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Supprimer'));
      await tester.pumpAndSettle();
      final int remaining = w.entries.where((e) => !e.deleted).length;
      check(remaining).equals(series.length - 1);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      check(w.entries.where((e) => !e.deleted).length).equals(series.length);
    },
  );
  testWidgets('un raccourci créé hors ligne reste modifiable dans le carnet', (
    tester,
  ) async {
    final w = LocalWorkspace();
    addTearDown(w.store.db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [workspaceProvider.overrideWith((_) => w)],
        child: const LatteApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liens'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter un lien'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).at(0), 'Bibliothèque');
    await tester.enterText(
      find.byType(EditableText).at(1),
      'https://bibliotheque.example/classe',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    check(find.text('Bibliothèque')).findsOne();
    check(w.entries.single.data['url']).equals('https://bibliotheque.example/classe');
    await tester.tap(find.bySemanticsLabel('Modifier Bibliothèque'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).at(0), 'CDI');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    check(w.entries.single.title).equals('CDI');
  });
  testWidgets(
    'les deux contenus et les deux devoirs sont lisibles avant de résoudre un conflit PRONOTE',
    (tester) async {
      final w = LocalWorkspace();
      addTearDown(w.store.db.close);
      w.session = const Session(
        origin: 'https://cafe.example',
        email: 'prof@example.test',
        token: 'test',
      );
      w.store.receive(w.session!.scope, {
        'id': 'cours',
        'revision': 2,
        'deleted': false,
        'data': {
          'kind': 'lesson',
          'title': 'Géométrie',
        },
      });
      w.journal.report([
        const JournalConflict(
          itemId: 'cours',
          revision: 2,
          remoteVersion: 'v8',
          local: {'content': 'Triangles', 'homework': 'Exercice 2'},
          remote: {'content': 'Triangles rectangles', 'homework': 'Exercice 3'},
        ),
      ]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => w)],
          child: const LatteApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Comparer une séance avec PRONOTE'));
      await tester.pumpAndSettle();
      check(find.text('Géométrie')).findsOne();
      for (final value in [
        'Séance · Triangles',
        'Séance · Triangles rectangles',
        'Travail à faire · Exercice 2',
        'Travail à faire · Exercice 3',
        'Conserver Café Latte',
        'Conserver PRONOTE',
      ]) {
        check(find.text(value)).findsOne();
      }
      check(tester.takeException()).isNull;
    },
  );
  testWidgets(
    'la vue Jour ouvre le contenu et les devoirs de la séance et conserve l’historique filtré',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = LocalWorkspace();
      addTearDown(workspace.store.db.close);
      final today = DateTime.now();
      for (final (id, group, offset) in [
        ('aujourdhui', '5e B', 0),
        ('precedent', '5e B', -7),
        ('autre', '4e A', -2),
        ('futur', '5e B', 4),
      ]) {
        final date = DateTime(today.year, today.month, today.day + offset, 9);
        workspace.store.edit(const Session.local().scope, id, {
          'kind': 'lesson',
          'title': id,
          'group': group,
          'start': date.toUtc().toIso8601String(),
          'content': 'Cours $id',
          'homework': 'Exercice $id',
          if (offset == 0) 'sourceStatusLabel': 'Cours déplacé',
        }, expectedGeneration: null);
      }
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => workspace)],
          child: const LatteApp(),
        ),
      );
      await tester.pumpAndSettle();
      check(find.byType(FBottomNavigationBarItem)).findsExactly(5);
      check(find.text('Séances')).findsOne();
      check(find.text('Liens')).findsOne();
      check(find.text('Cahier')).findsNothing();
      check(find.text('Matinée')).findsOne();
      check(find.byType(AgendaTile)).findsOne();
      check(find.text('Cours aujourdhui')).findsNothing();
      check(find.textContaining('Exercice aujourdhui')).findsNothing();
      check(find.textContaining('Cours déplacé')).findsOne();
      check(find.text('precedent')).findsNothing();

      await tester.tap(find.text('aujourdhui'));
      await tester.pumpAndSettle();
      final Finder scroll = find.byType(Scrollable).first;
      final Finder body = find.byType(LessonBodyEditor);
      await tester.scrollUntilVisible(body, 250, scrollable: scroll);
      check(tester.widget<LessonBodyEditor>(body).controller.document.toPlainText().trim()).equals('Cours aujourdhui');
      final Finder homework = find.widgetWithText(FTextField, 'Exercice aujourdhui');
      await tester.scrollUntilVisible(homework, 250, scrollable: scroll);
      check(homework).findsOne();
      await tester.tap(find.bySemanticsLabel('Retour').first);
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Filtres'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Toutes les classes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5e B').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Voir l’agenda'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semaine'));
      await tester.pumpAndSettle();
      check(find.textContaining('Semaine du ')).findsOne();
      check(find.textContaining('Cours déplacé')).findsOne();
      check(find.text('aujourdhui')).findsOne();
      check(find.text('precedent')).findsNothing();
      await tester.tap(find.text('Historique'));
      await tester.pumpAndSettle();
      check(find.text('precedent')).findsOne();
      check(find.text('autre')).findsNothing();
      check(find.text('futur')).findsNothing();
      await tester.ensureVisible(find.text('precedent'));
      await tester.tap(find.text('precedent'));
      await tester.pumpAndSettle();
      check(find.text('Titre de la séance')).findsOne();
      check(tester.takeException()).isNull;
    },
  );
  testWidgets(
    'les filtres établissement et classe passent du panneau à la ligne',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = LocalWorkspace();
      addTearDown(workspace.store.db.close);
      for (final (school, group) in [
        ('college-a', '6e 2'),
        ('college-b', '5e 1'),
      ]) {
        workspace.store.edit(const Session.local().scope, school, {
          'title': 'Maths $group',
          'kind': 'lesson',
          'group': group,
          'schoolPortal': 'https://$school.example.invalid/pronote',
          'start': DateTime.now().toUtc().toIso8601String(),
        }, expectedGeneration: null);
      }
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => workspace)],
          child: const LatteApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Filtres'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tous les établissements'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('college-a.example.invalid').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Toutes les classes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('6e 2').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Voir l’agenda'));
      await tester.pumpAndSettle();
      check(find.text('Maths 6e 2')).findsOne();
      check(find.text('Maths 5e 1')).findsNothing();
      tester.view.physicalSize = const Size(900, 900);
      await tester.pumpAndSettle();
      final Finder school = find.text('Établissement');
      final Finder group = find.text('Classe');
      check(tester.getTopLeft(school).dy).equals(tester.getTopLeft(group).dy);
      await tester.tap(find.text('college-a.example.invalid'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('college-b.example.invalid').last);
      await tester.pumpAndSettle();
      check(find.text('Maths 5e 1')).findsOne();
      check(find.text('Maths 6e 2')).findsNothing();
      check(tester.takeException()).isNull;
    },
  );
  testWidgets(
    'le cours PRONOTE verrouillé conserve le créneau et accepte le pense-bête hors ligne',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 1500);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = LocalWorkspace();
      addTearDown(workspace.store.db.close);
      final String scope = workspace.session!.scope;
      final String start = DateTime.now().toUtc().toIso8601String();
      workspace.store.edit(scope, 'cours', {
        'kind': 'lesson',
        'title': 'Mathématiques',
        'start': start,
        'fromFeed': true,
        'group': '4D',
        'location': 'B12',
        'content': 'Fractions',
        'journalAccess': 'locked',
      }, expectedGeneration: null);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => workspace)],
          child: const LatteApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mathématiques'));
      await tester.pumpAndSettle();
      check(find.text('Début')).findsOne();
      check(find.text('Fin')).findsOne();
      check(find.widgetWithText(FTextField, 'Salle')).findsNothing();
      check(find.text('B12')).findsOne();
      check(find.text('4D')).findsOne();
      check(
        tester
            .widget<FTextField>(
              find.widgetWithText(FTextField, 'Titre de la séance'),
            )
            .readOnly,
      ).isTrue;
      await tester.enterText(
        find.widgetWithText(FTextField, 'Ajouter une tâche'),
        'Prendre les compas',
      );
      await tester.scrollUntilVisible(
        find.text('Enregistrer'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      check(find.text('Ajouter un devoir')).findsNothing();
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      final Json data = workspace.store.get(scope, 'cours')!.data;
      check(data['todos'].single['text']).equals('Prendre les compas');
      check(data['content']).equals('Fractions');
      check(data['start']).equals(start);
      check(data.containsKey('end')).isFalse;
      check(data.containsKey('contentOps')).isFalse;
    },
  );
  testWidgets('une séance de 4D avec un ancien statut indisponible accepte la préparation hors ligne', (tester) async {
    final workspace = LocalWorkspace();
    addTearDown(workspace.store.db.close);
    final String scope = workspace.session!.scope;
    final DateTime today = DateTime.now();
    workspace.store.edit(scope, '4d', {
      'kind': 'lesson',
      'title': 'Mathématiques 4D',
      'start': DateTime(today.year, today.month, today.day, 14, 29).toUtc().toIso8601String(),
      'fromFeed': true,
      'journalAccess': 'unavailable',
    }, expectedGeneration: null);
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => workspace)], child: const LatteApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mathématiques 4D').first);
    await tester.pumpAndSettle();
    final Finder scrollable = find.byType(Scrollable).first;
    final Finder title = find.widgetWithText(FTextField, 'Titre de la séance');
    await tester.scrollUntilVisible(title, 320, scrollable: scrollable);
    await tester.enterText(title, 'Calcul mental');
    await tester.pumpAndSettle();
    final Finder save = find.widgetWithText(FButton, 'Enregistrer').hitTestable();
    await tester.scrollUntilVisible(save, 320, scrollable: scrollable);
    await tester.tap(save);
    await tester.pumpAndSettle();
    check(workspace.store.get(scope, '4d')!.data['lessonTitle']).equals('Calcul mental');
  });
  testWidgets('le contenu est copié depuis un cours en lecture seule et ajouté à un autre brouillon', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const channel = MethodChannel('fr.cafelatte/event-clipboard');
    final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
    String? marker;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'write') {
        marker = 'copie du carnet';
      }
      return marker;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final w = LocalWorkspace();
    addTearDown(w.store.db.close);
    final String scope = w.session!.scope;
    final String now = DateTime.now().toUtc().toIso8601String();
    final Json source = jsonDecode(File('../packages/shared/fixtures/event-content.json').readAsStringSync()) as Json;
    w.store.edit(scope, 'source', {...source, 'start': now}, expectedGeneration: null);
    w.store.edit(scope, 'target', {
      'kind': 'lesson',
      'title': 'Atelier destinataire',
      'start': now,
      'group': '5e B',
      'contentId': 'existant',
      'lessonTitle': 'Mise en route',
    }, expectedGeneration: null);
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => w)], child: const LatteApp()));
    await tester.pumpAndSettle();
    Future<void> press(String text) async {
      final Finder button = find.text(text).first;
      if (find.text(text).evaluate().isEmpty) {
        await tester.scrollUntilVisible(find.text(text), 320, scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    final Finder copy = find.bySemanticsLabel('Copier');
    final Finder paste = find.bySemanticsLabel('Coller');
    final Finder nothingToPaste = find.bySemanticsLabel('Copiez d’abord le contenu d’un événement.');
    await press('Atelier destinataire');
    await tester.scrollUntilVisible(nothingToPaste, 320, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.bySemanticsLabel('Retour').first);
    await tester.pumpAndSettle();
    await press('Atelier source');
    await tester.scrollUntilVisible(copy, 320, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(copy.first);
    await tester.pumpAndSettle();
    await tester.tap(copy.first);
    await tester.pumpAndSettle();
    check(w.eventClipboard.value!.notes).contains('Exercice 3 · lundi 7 décembre');
    check(w.eventClipboard.value!.omitted).isTrue;
    check(paste).findsNothing();
    check(nothingToPaste).findsNothing();
    await tester.tap(find.bySemanticsLabel('Retour').first);
    await tester.pumpAndSettle();
    await press('Atelier destinataire');
    await tester.scrollUntilVisible(paste, 320, scrollable: find.byType(Scrollable).first);
    check(find.text('Coller et remplacer')).findsNothing();
    await tester.ensureVisible(paste.first);
    await tester.pumpAndSettle();
    await tester.tap(paste.first);
    await tester.pumpAndSettle();
    check(find.text('Coller et remplacer')).findsOne();
    await press('Coller à la suite');
    check(w.store.get(scope, 'target')!.data.containsKey('assignments')).isFalse;
    marker = 'autre copie';
    await messenger.handlePlatformMessage(channel.name, const StandardMethodCodec().encodeMethodCall(const MethodCall('changed')), null);
    await tester.pumpAndSettle();
    check(paste).findsNothing();
    check(nothingToPaste.evaluate()).isNotEmpty;
    check(w.eventClipboard.value).isNull;
    await press('Enregistrer');
    final Json data = w.store.get(scope, 'target')!.data;
    check(data['group']).equals('5e B');
    check(data['contentId']).equals('existant');
    check(data['lessonTitle']).equals('Mise en route');
    final List<Json> added = (data['additionalContents'] as List<dynamic>).cast<Json>();
    check(added[0]['ops']).isA<List<dynamic>>().deepEquals(source['contentOps'] as List<dynamic>);
    check(added[0]['attachments']).isA<List<dynamic>>().deepEquals([source['attachments'][0]]);
    check(added.map((block) => block['plannedCategory']).toList()).deepEquals(['Cours', 'Travaux pratiques']);
    check(added[1].containsKey('id')).isFalse;
    final Json work = data['assignments'][0] as Json;
    check(work.containsKey('id')).isFalse;
    check(work['due']).equals('2026-12-07');
    check(data['todos']).isA<List<dynamic>>().isEmpty;
    Future<void> longPressLesson(String name) async {
      final Finder lesson = find.text(name).first;
      await tester.ensureVisible(lesson);
      await tester.longPress(lesson);
      await tester.pumpAndSettle();
    }

    await longPressLesson('Atelier source');
    check(tester.widget<FTile>(find.widgetWithText(FTile, 'Coller et remplacer')).enabled).equals(false);
    await press('Copier');
    await press('Semaine');
    final Finder targetPeriod = find.descendant(of: find.byType(WeekAgenda), matching: find.bySemanticsLabel(RegExp('Atelier destinataire'))).first;
    // Early hours would otherwise stop under the fixed header of the week.
    await Scrollable.ensureVisible(tester.element(targetPeriod), alignment: .5);
    await tester.pumpAndSettle();
    await tester.longPress(targetPeriod);
    await tester.pumpAndSettle();
    await press('Coller et remplacer');
    check(find.text('Contenu remplacé dans le brouillon.').hitTestable()).findsOne();
    check(w.store.get(scope, 'target')!.data['lessonTitle']).equals('Mise en route');
    await press('Enregistrer');
    final Json replaced = w.store.get(scope, 'target')!.data;
    check(replaced['lessonTitle']).equals('Les triangles');
    check(replaced['contentId']).equals('existant');
    check((replaced['categoryDrafts'] as Json).values.single).equals('Cours');
    check((replaced['additionalContents'] as List<dynamic>).single['plannedCategory']).equals('Travaux pratiques');
    check((replaced['assignments'] as List<dynamic>).length).equals(1);
    check(replaced['start']).equals(now);
    check(tester.takeException()).isNull;
  });

  testWidgets('retirer le premier contenu conserve le titre, le texte et le type du suivant', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final w = LocalWorkspace();
    addTearDown(w.store.db.close);
    final String scope = w.session!.scope;
    w.store.edit(scope, 'atelier', {
      'kind': 'lesson',
      'title': 'Atelier à deux contenus',
      'start': DateTime.now().toUtc().toIso8601String(),
      'lessonTitle': 'Introduction',
      'contentId': 'original',
      'additionalContents': [
        {
          'title': 'Constructions',
          'ops': [
            {'insert': 'Tracer un triangle.\n'},
          ],
          'attachments': [],
        },
      ],
    }, expectedGeneration: null);
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => w)], child: const LatteApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atelier à deux contenus').first);
    await tester.pumpAndSettle();
    final Finder scroll = find.byType(Scrollable).first;
    final Finder secondType = find.text('Type du contenu 2');
    await tester.scrollUntilVisible(secondType, 300, scrollable: scroll);
    check(find.text('Titre du contenu 1')).findsOne();
    check(find.text('Texte du contenu 1')).findsOne();
    await tester.ensureVisible(secondType);
    await tester.tap(find.ancestor(of: secondType, matching: find.byWidgetPredicate((w) => w is FSelect<String>)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Travaux pratiques').last);
    await tester.pumpAndSettle();
    final Finder remove = find.text('Retirer ce contenu').first;
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    check(find.text('Retirer ce contenu')).findsNothing();
    check(find.text('Type de contenu')).findsOne();
    await tester.scrollUntilVisible(find.text('Enregistrer'), 300, scrollable: scroll);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final Json data = w.store.get(scope, 'atelier')!.data;
    check(data['lessonTitle']).equals('Constructions');
    check(data['content']).equals('Tracer un triangle.');
    check(data['plannedCategory']).equals('Travaux pratiques');
    check(data.containsKey('contentId')).isFalse;
    check(data['additionalContents']).isA<List<dynamic>>().isEmpty;
    check(tester.takeException()).isNull;
  });

  testWidgets('un type peut être préparé hors ligne pour le deuxième contenu', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 1500);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final w = LocalWorkspace();
    addTearDown(w.store.db.close);
    final String scope = w.session!.scope;
    w.store.edit(scope, 'seance', {
      'kind': 'lesson',
      'title': 'Séance à deux blocs',
      'start': DateTime.now().toUtc().toIso8601String(),
      'lessonCategories': [
        {'key': 'b1', 'title': 'Évaluation', 'name': 'Devoir sur table'},
        {'key': 'b2', 'title': 'Correction', 'name': 'Cours'},
      ],
      'categoryOptions': ['Devoir sur table', 'Cours', 'Atelier local'],
    }, expectedGeneration: null);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [workspaceProvider.overrideWith((_) => w)],
        child: const LatteApp(),
      ),
    );
    await tester.pumpAndSettle();
    check(find.text('Devoir sur table · Cours')).findsOne();
    await tester.tap(find.text('Séance à deux blocs'));
    await tester.pumpAndSettle();
    final Finder field = find
        .ancestor(
          of: find.text('Type du contenu 2 · Correction'),
          matching: find.byWidgetPredicate((w) => w is FSelect<String>),
        )
        .first;
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atelier local').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Enregistrer'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final Json data = w.store.get(scope, 'seance')!.data;
    check(data['categoryDrafts']).isA<Map<dynamic, dynamic>>().deepEquals({'b2': 'Atelier local'});
    check(data['lessonCategories'][0]['name']).equals('Devoir sur table');
    check(tester.takeException()).isNull;
  });
  testWidgets(
    'une note et un écran de classe sont enregistrés depuis les vues mobiles',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = LocalWorkspace();
      addTearDown(workspace.store.db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => workspace)],
          child: const LatteApp(),
        ),
      );
      await tester.pumpAndSettle();
      check(find.text('La journée est libre')).findsOne();
      // The agenda adds lessons and events only.
      await tester.tap(find.bySemanticsLabel('Ajouter').first);
      await tester.pumpAndSettle();
      check(find.text('Événement')).findsOne();
      check(find.text('Note')).findsNothing();
      await tester.tap(find.bySemanticsLabel('Retour').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pense-bête').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajouter'));
      await tester.pumpAndSettle();
      // The memo offers its own kinds, unlike the agenda.
      check(find.text('Cours')).findsNothing();
      check(find.text('Tâche')).findsOne();
      await tester.tap(find.text('Note'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(FTextFormField, 'Titre'),
        'Préparer le conseil',
      );
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      check(find.text('Préparer le conseil')).findsOne();
      check(workspace.entries.single.kind).equals('note');
      await tester.tap(find.text('Écran').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nouvel écran'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(FTextFormField, 'Nom de l’écran'),
        'Entrée en classe',
      );
      // The selection handle of the field would otherwise catch the drag.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Horloge numérique').hitTestable(),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Horloge numérique'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Valider'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Enregistrer'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      check(find.text('Entrée en classe')).findsOne();
      final Entry board = workspace.entries.singleWhere((e) => e.kind == 'board');
      check(board.data['layout']['widgets'].single['type']).equals('clock');
      check(tester.takeException()).isNull;
    },
  );
}
