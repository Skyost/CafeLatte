import 'dart:io';

import 'package:cafe_latte/app.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:checks/checks.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:simple_secure_storage/simple_secure_storage.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../../support/finder_checks.dart';
import '../../../support/silent_reminders.dart';

class _Workspace extends Workspace {
  _Workspace({super.api}) : super(reminders: SilentReminderScheduler()) {
    store = AgendaStore(db: sqlite3.openInMemory());
    ready = true;
  }

  @override
  Future<void> initialize() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await (FontLoader(
      'DM Sans',
    )..addFont(rootBundle.load('assets/fonts/DMSans-Regular.ttf'))).load();
  });
  const custom = 'http://college.example.test:3027';
  const old = Session(
    origin: 'https://ancien.example.test',
    email: 'prof@example.test',
    token: 'ancien',
  );

  test('accepte les origines HTTP et HTTPS explicites', () {
    check(normalizeOrigin(' https://College.test/ ')).equals('https://college.test');
    check(normalizeOrigin('http://192.168.1.42:3027/')).equals('http://192.168.1.42:3027');
    check(normalizeOrigin('http://[fd00::42]:3027/')).equals('http://[fd00::42]:3027');
    for (final address in [
      'college.test',
      'ftp://college.test',
      'http://user@college.test',
      'http://college.test/carnet',
      'http://college.test?token=x',
      'http://college.test#fragment',
    ]) {
      check(() => normalizeOrigin(address)).throws<FormatException>();
    }
  });

  test(
    'le choix de l’instance persiste après réouverture du carnet SQLite',
    () {
      final Directory directory = Directory.systemTemp.createTempSync();
      addTearDown(() => directory.deleteSync(recursive: true));
      final path = '${directory.path}/carnet.sqlite3';
      final w = Workspace()..store = AgendaStore(db: sqlite3.open(path));
      const configured = String.fromEnvironment('CAFELATTE_INSTANCE');
      check(w.preferredInstance).equals(configured.trim().isEmpty ? 'https://carnet.cafe-latte.fr' : configured.trim());
      w.session = old;
      check(w.preferredInstance).equals(old.origin);
      w.setPreferredInstance('$custom/');
      w.store.db.close();
      final reopened = AgendaStore(db: sqlite3.open(path));
      addTearDown(reopened.db.close);
      check(reopened.preferredInstance).equals(custom);
    },
  );

  testWidgets(
    'l’adresse proposée à la connexion peut être modifiée et rétablie',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final w = _Workspace();
      addTearDown(w.store.db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => w)],
          child: const LatteApp(),
        ),
      );
      await tester.pumpAndSettle();
      // The server stays behind the advanced settings of the sign-in form.
      await tester.tap(find.text('Me connecter'));
      await tester.pumpAndSettle();
      check(find.text('Serveur du carnet').hitTestable()).findsNothing();
      await tester.tap(find.text('Paramètres avancés'));
      await tester.pumpAndSettle();
      final Finder address = find.byType(EditableText).at(1);
      check(find.text(defaultInstance)).findsOne();
      check(find.text('Enregistrer')).findsNothing();

      Future<void> press(String text) async {
        await tester.ensureVisible(find.text(text));
        await tester.pumpAndSettle();
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      await tester.enterText(address, '$custom/connexion');
      await tester.pumpAndSettle();
      check(find.textContaining('circulent en clair')).findsOne();
      await press('Enregistrer');
      check(find.textContaining('sans chemin')).findsOne();
      check(w.preferredInstance).equals(defaultInstance);
      await tester.enterText(address, '$custom/');
      await press('Enregistrer');
      check(find.text(custom)).findsOne();
      check(w.preferredInstance).equals(custom);
      check(find.text('Enregistrer')).findsNothing();
      await press('Rétablir l’adresse par défaut');
      check(find.text(defaultInstance)).findsOne();
      check(w.preferredInstance).equals(defaultInstance);

      // An address typed without being saved is checked, then used, when asking for the code.
      await tester.enterText(address, '$custom/connexion');
      await press('Recevoir mon code');
      check(find.textContaining('sans chemin')).findsOne();
      check(w.preferredInstance).equals(defaultInstance);
      await tester.ensureVisible(address);
      await tester.tap(address);
      await tester.pumpAndSettle();
      await tester.enterText(address, custom);
      await tester.pumpAndSettle();
      check(find.textContaining('sans chemin')).findsNothing();
      await press('Recevoir mon code');
      check(w.preferredInstance).equals(custom);
    },
  );

  testWidgets('une panne conserve le carnet hors ligne et une suppression distante efface son cache à la reconnexion', (tester) async {
    const storage = MethodChannel('fr.skyost.simple_secure_storage');
    final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(storage, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(storage, null));
    await SimpleSecureStorage.initialize();
    bool erased = false;
    final client = MockClient(
      (_) async =>
          erased ? http.Response('{"data":{"code":"account_deleted","message":"Compte supprimé."}}', 410, headers: {'content-type': 'application/json; charset=utf-8'}) : http.Response('{}', 503),
    );
    addTearDown(client.close);
    final w = _Workspace(api: AgendaApi(client: client))..session = old;
    addTearDown(w.store.db.close);
    w.store.edit(old.scope, 'brouillon', {'kind': 'note', 'title': 'En attente'}, expectedGeneration: null);
    await check(w.eraseNotebook(old)).throws<Exception>();
    check(w.session).equals(old);
    check(w.store.get(old.scope, 'brouillon')).isNotNull();
    erased = true;
    await w.sync();
    check(w.session).isNull;
    check(w.store.get(old.scope, 'brouillon')).isNull;
  });

  for (final local in [true, false]) {
    testWidgets('annuler puis supprimer un carnet ${local ? 'local' : 'synchronisé'} sur téléphone', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const storage = MethodChannel('fr.skyost.simple_secure_storage');
      final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(storage, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(storage, null));
      await SimpleSecureStorage.initialize();
      int deletes = 0;
      final client = MockClient((request) async {
        if (request.method == 'DELETE') {
          deletes++;
          check(request.url.path).equals('/api/auth/account');
          check(request.headers['Authorization']).equals('Bearer ancien');
          check(request.body).contains(old.email);
        }
        return http.Response('{}', 200);
      });
      addTearDown(client.close);
      final Session owner = local ? const Session.local() : old;
      final Session other = local ? old : const Session.local();
      final w = _Workspace(api: AgendaApi(client: client))..session = owner;
      addTearDown(w.store.db.close);
      for (final String scope in [owner.scope, other.scope]) {
        w.store.edit(scope, 'note', {'kind': 'note', 'title': 'Brouillon'}, expectedGeneration: null);
        w.store.cacheFile(scope, 'document', Uint8List.fromList([42]));
      }
      await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => w)], child: const LatteApp()));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Paramètres'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Mon compte'));
      await tester.tap(find.text('Mon compte'));
      await tester.pumpAndSettle();
      final Finder action = find.text(local ? 'Supprimer le carnet local' : 'Supprimer mon compte');
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      await tester.tap(action);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      check(w.store.get(owner.scope, 'note')).isNotNull();
      check(deletes).equals(0);
      await tester.tap(action);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer définitivement'));
      await tester.pumpAndSettle();
      check(w.session).isNull;
      check(deletes).equals(local ? 0 : 1);
      check(w.store.get(owner.scope, 'note')).isNull;
      check(w.store.fileBytes(owner.scope, 'document')).isNull;
      check(w.store.get(other.scope, 'note')).isNotNull();
      check(w.store.fileBytes(other.scope, 'document')).isNotNull();
    });
  }

  testWidgets(
    'changer d’instance depuis le compte isole les jetons et les brouillons',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const storage = MethodChannel('fr.skyost.simple_secure_storage');
      final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(storage, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(storage, null));
      await SimpleSecureStorage.initialize();

      final requests = <http.Request>[];
      final Set<String> publicOrigins = {};
      final client = MockClient((request) async {
        if (request.url.host == 'calendrier.api.gouv.fr') {
          check(request.headers['Authorization']).isNull;
          check(request.url.path).equals('/jours-feries/metropole.json');
          return http.Response('{"2026-12-25":"Jour de Noël"}', 200);
        }
        if (request.url.path == '/api/instance') {
          check(request.headers['Authorization']).isNull;
          publicOrigins.add(request.url.origin);
          return http.Response('{}', 200);
        }
        requests.add(request);
        return http.Response(switch (request.url.path) {
          '/api/auth/verify' => '{"email":"prof@example.test","token":"nouveau"}',
          '/api/items' => '{"items":[]}',
          '/api/integrations/journal/sync' => '{"status":"disabled"}',
          _ => '{}',
        }, 200);
      });
      addTearDown(client.close);
      final w = _Workspace(api: AgendaApi(client: client))..session = old;
      addTearDown(w.store.db.close);
      w.store.edit(old.scope, 'note', {
        'kind': 'note',
        'title': 'Brouillon',
      }, expectedGeneration: null);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => w)],
          child: const LatteApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Paramètres'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Mon compte'));
      await tester.tap(find.text('Mon compte'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Serveur du carnet'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(find.byType(EditableText), custom);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer'));
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      check(w.session).identicalTo(old);
      expect(publicOrigins, {old.origin});
      check(requests.single.url.toString()).equals('${old.origin}/api/billing');
      check(requests.single.headers['Authorization']).equals('Bearer ancien');
      requests.clear();
      await tester.ensureVisible(find.text('Se connecter à ce serveur'));
      await tester.tap(find.text('Se connecter à ce serveur'));
      await tester.pumpAndSettle();
      check(w.session).isNull;
      check(requests.single.url.toString()).equals('${old.origin}/api/auth/logout');
      check(requests.single.headers['Authorization']).equals('Bearer ancien');
      // The account action leads straight to the form, the welcome screen waiting underneath.
      check(find.text('Ouvrir mon carnet')).findsOne();
      await tester.enterText(find.byType(EditableText).first, old.email);
      await tester.ensureVisible(find.text('Recevoir mon code'));
      await tester.tap(find.text('Recevoir mon code'));
      await tester.pumpAndSettle();
      // A verification code belongs to the instance that issued it.
      w.setPreferredInstance(defaultInstance);
      await tester.enterText(find.byType(EditableText), '123456');
      await tester.ensureVisible(find.text('Se connecter'));
      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();
      check(w.session?.origin).equals(custom);
      expect(publicOrigins, {old.origin, custom});
      check(find.text('Connexion')).findsNothing();
      check(w.entries).isEmpty;
      check(w.store.get(old.scope, 'note')?.dirty).equals(true);
      for (final http.Request request in requests.skip(1)) {
        check(request.url.origin).equals(custom);
        check(request.headers['Authorization']).equals(request.url.path.startsWith('/api/auth/') ? null : 'Bearer nouveau');
      }
    },
  );
}
