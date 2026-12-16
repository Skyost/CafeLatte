import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

const session = Session(
  origin: 'https://instance.example',
  email: 'enseignant@example.test',
  token: 'secret',
);
Json data(String title) => {'kind': 'note', 'title': title};
Json remote(String id, int rev, String title, {bool removed = false}) => {
  'id': id,
  'revision': rev,
  'deleted': removed,
  'data': data(title),
};
void main() {
  late AgendaStore store;
  final String scope = session.scope;
  const id = '20b23377-68e4-4bfa-98a9-832890106739';
  setUp(() => store = AgendaStore(db: sqlite3.openInMemory()));
  tearDown(() => store.db.close());
  test('une séance disparue reste visible pendant la préparation hors ligne et après confirmation', () {
    final Json lesson = {'kind': 'lesson', 'title': 'Sortie', 'sourceStatus': 'absent', 'hiddenByAbsence': true};
    store.receive(scope, {...remote(id, 1, 'Sortie'), 'data': lesson});
    check(store.get(scope, id)!.hidden).isTrue;
    store.edit(scope, id, {...lesson, 'content': 'Préparer'}, expectedGeneration: 1);
    final Entry sent = store.get(scope, id)!;
    check(sent.hidden).isFalse;
    store.acknowledge(scope, sent, {
      ...remote(id, 2, 'Sortie'),
      'data': {...sent.data, 'hiddenByAbsence': false},
    });
    check(store.get(scope, id)!.dirty).isFalse;
    check(store.get(scope, id)!.hidden).isFalse;
    store.edit(scope, id, {...lesson, 'content': 'Nouvelle saisie'}, expectedGeneration: sent.generation);
    store.acknowledge(scope, sent, {
      ...remote(id, 3, 'Sortie'),
      'data': {...lesson, 'hiddenByAbsence': false},
    });
    check(store.get(scope, id)!.data['content']).equals('Nouvelle saisie');
  });

  test('le nettoyage annuel isole uniquement la saisie en attente sans nouvel envoi', () async {
    final Json lesson = {'kind': 'lesson', 'title': 'Angles', 'content': 'À conserver'};
    store.receive(scope, remote(id, 1, 'Avant'));
    store.receive(scope, remote('clean', 1, 'Avant'));
    store.edit(scope, id, lesson, expectedGeneration: 1);
    final Json page = {
      'items': [
        for (final key in [id, 'clean'])
          {
            ...remote(key, 2, 'Effacée', removed: true),
            'data': {...data('Effacée'), 'annualReset': true},
          },
      ],
    };
    final AgendaApi api = AgendaApi(
      client: MockClient((request) async {
        check(request.method).equals('GET');
        return http.Response.bytes(utf8.encode(jsonEncode(page)), 200);
      }),
    );
    await api.sync(store, session);
    await api.sync(store, session);
    check(store.get(scope, id)!.deleted).isTrue;
    check(store.get(scope, id)!.dirty).isFalse;
    check(store.annualCopies('autre')).isEmpty;
    final AgendaStore reopened = AgendaStore(db: store.db);
    final Entry copy = reopened.annualCopies(scope).single;
    check(copy.data).deepEquals(lesson);
    check(reopened.hasAnnualCopies(scope)).isTrue;
    reopened.discardAnnualCopy(scope, copy);
    check(reopened.hasAnnualCopies(scope)).isFalse;
    check(store.get(scope, id)!.deleted).isTrue;
  });
  test('un effacement reçu pendant un envoi conserve la dernière saisie jusqu’à l’effacement du compte', () {
    store.edit(scope, id, data('Envoi'), expectedGeneration: null);
    final Entry sent = store.get(scope, id)!;
    store.edit(scope, id, data('Dernière saisie'), expectedGeneration: sent.generation);
    store.acknowledge(scope, sent, {
      ...remote(id, 2, 'Effacée', removed: true),
      'data': {...data('Effacée'), 'annualReset': true},
    });
    check(store.annualCopies(scope).single.title).equals('Dernière saisie');
    store.eraseNotebook(scope);
    check(store.annualCopies(scope)).isEmpty;
  });
  test('une série est atomique si un identifiant est déjà pris', () {
    store.receive(scope, remote('taken', 1, 'Autre fiche'));
    check(() => store.createSeries(scope, {'first': data('Essai'), 'taken': data('Doublon')})).throws<StateError>();
    check(store.get(scope, 'first')).isNull;
    check(store.get(scope, 'taken')!.title).equals('Autre fiche');
    store.createSeries(scope, {'first': data('Premier'), 'second': data('Suivant')});
    check(store.pendingCount(scope)).equals(2);
    check(store.uploads(scope).length).equals(2);
    store.receive(scope, remote('second', 1, 'Conflit'));
    check(store.pendingCount(scope)).equals(2);
    check(store.uploads(scope).single.id).equals('first');
    check(store.pendingCount('autre')).equals(0);
  });
  test('un conflit conserve les deux versions et une suppression distante', () {
    store.receive(scope, remote(id, 1, 'Avant'));
    store.edit(
      scope,
      id,
      data('Sur mon téléphone'),
      expectedGeneration: store.get(scope, id)!.generation,
    );
    store.receive(scope, remote(id, 2, 'Avant', removed: true));
    Entry current = store.get(scope, id)!;
    check(current.data['title']).equals('Sur mon téléphone');
    check(current.conflict!['deleted']).equals(true);
    store.resolve(scope, current, useLocal: true);
    current = store.get(scope, id)!;
    check(current.revision).equals(2);
    check(current.dirty).equals(true);
    check(current.conflict).isNull;
    store.receive(scope, remote(id, 3, 'Serveur'));
    store.resolve(scope, store.get(scope, id)!, useLocal: false);
    check(store.get(scope, id)!.dirty).equals(false);
    check(store.get(scope, id)!.title).equals('Serveur');
  });
  test('une restauration réinitialise le cache et préserve le brouillon hors ligne', () {
    store.receivePage(scope, {
      'cursor': 50,
      'items': [
        remote('clean', 8, 'Ancien'),
        remote('dirty', 7, 'Serveur'),
        remote('obsolete', 5, 'Obsolète'),
      ],
    }, 0);
    store.edit(scope, 'dirty', data('Brouillon'), expectedGeneration: 1);
    final Map<String, Object> restored = {
      'reset': true,
      'cursor': 10,
      'items': [
        remote('clean', 2, 'Restauré'),
        remote('dirty', 1, 'Autre version'),
      ],
    };
    store.receivePage(scope, restored, 50);
    store.receivePage(scope, {'reset': true, 'cursor': 0, 'items': []}, 50);
    check(store.position(scope)).equals(10);
    check(store.get(scope, 'obsolete')).isNull;
    check(store.get(scope, 'clean')!.title).equals('Restauré');
    check(store.get(scope, 'dirty')!.title).equals('Brouillon');
    check(store.get(scope, 'dirty')!.conflict!['revision']).equals(1);
  });
  test('une réponse perdue est acquittée par le pull suivant', () {
    store.edit(scope, id, data('Texte'), expectedGeneration: null);
    store.receive(scope, remote(id, 1, 'Texte'));
    check(store.get(scope, id)!.dirty).equals(false);
    check(store.get(scope, id)!.revision).equals(1);
  });
  test('les écritures hors ligne persistent par compte et par instance', () {
    final Directory temp = Directory.systemTemp.createTempSync();
    addTearDown(() => temp.deleteSync(recursive: true));
    final path = '${temp.path}/db';
    var disk = AgendaStore(db: sqlite3.open(path));
    disk.edit(scope, id, data('À revoir'), expectedGeneration: null);
    disk.db.close();
    disk = AgendaStore(db: sqlite3.open(path));
    check(disk.list(scope).single.dirty).equals(true);
    check(
      disk.list(
        const Session(
          origin: 'https://autre.example',
          email: 'enseignant@example.test',
          token: 'a',
        ).scope,
      ),
    ).isEmpty;
    check(
      disk.list(
        const Session(
          origin: 'https://instance.example',
          email: 'autre@example.test',
          token: 'a',
        ).scope,
      ),
    ).isEmpty;
    check(disk.list(const Session.local().scope)).isEmpty;
    disk.db.close();
  });
  test('une modification pendant le PUT reste à transmettre', () async {
    final started = Completer<void>();
    final finish = Completer<void>();
    store.edit(scope, id, data('Version envoyée'), expectedGeneration: null);
    final api = AgendaApi(
      client: MockClient((request) async {
        check(request.headers['Authorization']).equals('Bearer secret');
        if (request.method == 'GET') {
          return http.Response('{"items":[]}', 200);
        }
        check(request.method).equals('PUT');
        check(request.url.path).equals('/api/items/$id');
        check(jsonDecode(request.body)['baseRevision']).equals(0);
        started.complete();
        await finish.future;
        return http.Response.bytes(
          utf8.encode(jsonEncode({'item': remote(id, 1, 'Version envoyée')})),
          200,
        );
      }),
    );
    final Future<void> sync = api.sync(store, session);
    await started.future;
    store.edit(scope, id, data('Version suivante'), expectedGeneration: 1);
    finish.complete();
    await sync;
    final Entry row = store.get(scope, id)!;
    check(row.revision).equals(1);
    check(row.dirty).equals(true);
    check(row.title).equals('Version suivante');
  });
  test('une coupure réseau conserve la file de modifications', () async {
    store.edit(scope, id, data('Demain'), expectedGeneration: null);
    final api = AgendaApi(
      client: MockClient((_) async => throw const SocketException('offline')),
    );
    await check(api.sync(store, session)).throws<SocketException>();
    check(store.get(scope, id)!.dirty).equals(true);
  });
  test(
    'un 409 entre lecture et écriture rapatrie la version concurrente',
    () async {
      store.receive(scope, remote(id, 1, 'Avant'));
      store.edit(scope, id, data('Local'), expectedGeneration: 1);
      var pulls = 0;
      final api = AgendaApi(
        client: MockClient((req) async {
          if (req.method == 'PUT') {
            return http.Response('{}', 409);
          }
          return http.Response(
            jsonEncode({
              'items': [remote(id, ++pulls, pulls == 1 ? 'Avant' : 'Distant')],
            }),
            200,
          );
        }),
      );
      await api.sync(store, session);
      check(store.get(scope, id)!.conflict!['data']['title']).equals('Distant');
      check(store.get(scope, id)!.title).equals('Local');
    },
  );
  test(
    'la fiche ouverte avant une modification distante ne remplace pas celle-ci',
    () {
      store.receive(scope, remote(id, 1, 'Avant'));
      final Entry opened = store.get(scope, id)!;
      store.receive(scope, remote(id, 2, 'Après'));
      check(
        () => store.edit(
          scope,
          id,
          data('Brouillon'),
          expectedGeneration: opened.generation,
        ),
      ).throws<StateError>();
      check(store.get(scope, id)!.title).equals('Après');
    },
  );
}
