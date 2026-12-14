import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/backup/data/notebook_archive.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final Uint8List fixture = File('../packages/shared/fixtures/notebook-v1.json').readAsBytesSync();
  test('les styles de texte et l’alignement des séances sont conservés dans la sauvegarde', () {
    final Json raw = jsonDecode(utf8.decode(fixture)) as Json;
    final Json lesson = raw['items'][0]['data'] as Json;
    const List<Json> ops = [
      {
        'insert': 'x',
        'attributes': {'color': '#815325', 'background': '#fff3b6'},
      },
      {
        'insert': '1',
        'attributes': {'script': 'sub'},
      },
      {
        'insert': '2',
        'attributes': {'script': 'super'},
      },
      {
        'insert': '\n',
        'attributes': {'align': 'center'},
      },
    ];
    lesson['content'] = 'x12';
    lesson['contentOps'] = ops;
    final NotebookArchive archive = NotebookArchive.read(Uint8List.fromList(utf8.encode(jsonEncode(raw))));
    check(archive.items.first['data']['contentOps']).isA<List<dynamic>>().deepEquals(ops);
  });
  test('restauration web vers mobile hors ligne, puis export avec les mêmes fichiers et identifiants', () async {
    final db = AgendaStore(db: sqlite3.openInMemory());
    addTearDown(db.db.close);
    final archive = NotebookArchive.read(fixture);
    check(archive.restore(db, 'local')).equals(5);
    final Entry row = db.get('local', archive.items.first['id'] as String)!;
    db.edit('local', row.id, {
      ...row.data,
      'content': 'Version du téléphone',
      'schoolId': 'privé',
    }, expectedGeneration: row.generation);
    check(archive.restore(db, 'local')).equals(0);
    final Uint8List copy = await NotebookArchive.export(
      db.list('local'),
      (id) async => db.fileBytes('local', id)!,
    );
    final restored = NotebookArchive.read(copy);
    check(restored.restore(db, 'autre')).equals(5);
    check(restored.files.values.single).deepEquals(archive.files.values.single);
    final Entry next = db.get('autre', row.id)!;
    check(next.data['schoolId']).isNull;
    check(next.data['content']).equals('Version du téléphone');
    check(next.data['assignments']).isA<Iterable<dynamic>>().deepEquals(row.data['assignments'] as Iterable<dynamic>);
    db.edit(
      'autre',
      next.id,
      next.data,
      expectedGeneration: next.generation,
      deleted: true,
    );
    check(archive.restore(db, 'autre')).equals(1);
    check(db.get('autre', next.id)!.deleted).isFalse;
    final Entry current = db.get('autre', next.id)!;
    db.edit(
      'autre',
      next.id,
      {'kind': 'note', 'title': 'Fiche effacée', 'annualReset': true},
      expectedGeneration: current.generation,
      deleted: true,
    );
    check(archive.erasedCount(db, 'autre')).equals(1);
    check(archive.restore(db, 'autre')).equals(0);
    check(db.get('autre', next.id)!.deleted).isTrue;
  });
  test('une copie du nettoyage annuel reste exportable hors ligne avec ses pièces jointes', () async {
    final AgendaStore db = AgendaStore(db: sqlite3.openInMemory());
    addTearDown(db.db.close);
    final NotebookArchive source = NotebookArchive.read(fixture);
    source.restore(db, 'école');
    final String id = source.items.first['id'] as String;
    db.receive('école', {
      'id': id,
      'revision': 2,
      'deleted': true,
      'data': {'kind': 'note', 'title': 'Fiche effacée', 'annualReset': true},
    });
    final Uint8List bytes = await NotebookArchive.export(db.annualCopies('école'), (file) async => db.fileBytes('école', file)!);
    final NotebookArchive recovered = NotebookArchive.read(bytes);
    check(recovered.items.single['id']).equals(id);
    check(recovered.files.keys.single).equals(source.files.keys.single);
    check(recovered.restore(db, 'école')).equals(0);
    check(recovered.restore(db, 'local')).equals(1);
    check(db.get('local', id)!.title).equals(db.annualCopies('école').single.title);
  });
  for (final fromUpload in [false, true]) {
    test('une suppression en attente conserve l’effacement annuel reçu par ${fromUpload ? 'accusé de réception' : 'synchronisation'}', () {
      final db = AgendaStore(db: sqlite3.openInMemory());
      addTearDown(db.db.close);
      final archive = NotebookArchive.read(fixture);
      final Json lesson = archive.items.first;
      final id = lesson['id'] as String;
      db.receive('compte', {...lesson, 'revision': 1, 'deleted': false});
      final Entry local = db.get('compte', id)!;
      db.edit('compte', id, local.data, deleted: true, expectedGeneration: local.generation);
      final Json cleared = {
        'id': id,
        'revision': 2,
        'deleted': true,
        'data': {'kind': 'note', 'title': 'Fiche effacée', 'annualReset': true},
      };
      if (fromUpload) {
        db.acknowledge('compte', db.get('compte', id)!, cleared);
      } else {
        db.receive('compte', cleared);
      }

      check(archive.erasedCount(db, 'compte')).equals(1);
      check(archive.restore(db, 'compte')).equals(archive.items.length - 1);
      final Entry after = db.get('compte', id)!;
      check(after.deleted).isTrue;
      check(after.dirty).isFalse;
      check(db.annualCopies('compte')).isEmpty;
      check(after.data).deepEquals(cleared['data'] as Json);
      check(db.fileBytes('compte', archive.files.keys.single)).isNull;
    });
  }
  test('une archive altérée, incomplète ou en double est rejetée avant la restauration', () {
    for (final alter in <void Function(Json)>[
      (raw) => raw['version'] = 9,
      (raw) => raw['items'][0]['data']['contentOps'][0]['attributes'] = {'color': 'url(test)'},
      (raw) => raw['items'][0]['data']['contentOps'][0]['attributes'] = {'align': 'invalide'},
      (raw) => raw['files'].clear(),
      (raw) => raw['files'][raw['files'].keys.first] = base64Encode([42]),
      (raw) => raw['items'].add(raw['items'].first),
      (raw) => raw['items'][0]['data']['attachments'] = 'invalide',
      (raw) => raw['items'][0]['data']['contentOps'][0]['attributes'] = {'script': 'invalide'},
    ]) {
      final raw = jsonDecode(utf8.decode(fixture)) as Json;
      alter(raw);
      check(
        () => NotebookArchive.read(
          Uint8List.fromList(utf8.encode(jsonEncode(raw))),
        ),
      ).throws<FormatException>();
    }
  });
}
