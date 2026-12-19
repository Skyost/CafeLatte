import 'dart:convert';

import 'package:cafe_latte/app.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

/// Files returned together by the device picker, without filesystem or platform I/O.
final class _MemoryFile extends PlatformFile {
  _MemoryFile(this.name);
  @override
  final String name;
  @override
  Uri get uri => Uri.dataFromString(name);
  @override
  int lengthSync() => utf8.encode(name).length;
  @override
  Future<int> length() async => lengthSync();
  @override
  Future<Uint8List> readAsBytes() async => utf8.encode(name);
  @override
  Stream<Uint8List> readAsByteStream() => Stream.fromFuture(readAsBytes());
  @override
  Never get xFile => throw UnsupportedError('Utiliser les octets du document.');
}

/// Simulates a teacher selecting two device files in one operation.
class _DevicePicker extends FilePickerPlatform {
  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => [_MemoryFile('Énoncé.txt'), _MemoryFile('Annexe.txt')];
}

/// Keeps a signed-in notebook in memory while exercising the native agenda and editor.
class _Workspace extends Workspace {
  _Workspace(AgendaApi api) : super(api: api);

  @override
  Future<void> initialize() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await (FontLoader('DM Sans')..addFont(rootBundle.load('assets/fonts/DMSans-Regular.ttf'))).load();
    await (FontLoader('DM Serif Text')..addFont(rootBundle.load('assets/fonts/DMSerifText-Regular.ttf'))).load();
  });
  testWidgets('le sélecteur conserve la référence PRONOTE pendant la copie et le remplacement sur téléphone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const channel = MethodChannel('fr.cafelatte/event-clipboard');
    final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => 'marque');
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    const file = {'label': 'Géométrie.pdf', 'providerName': 'Géométrie.pdf', 'libraryId': 'recent'};
    String currentName = 'Géométrie.pdf';
    bool removed = false;
    final edits = <String>[];
    final requests = <String>[];
    final client = MockClient((r) async {
      final Json payload = r.body.isEmpty ? {} : jsonDecode(r.body) as Json;
      if (payload['action'] == 'library') {
        if (payload['edit'] case final Json edit) {
          edits.add(edit['operation'] as String);
          if (edit['operation'] == 'rename') {
            expect(edit['file']['libraryId'], 'recent');
            currentName = edit['name'] as String;
          } else {
            expect(edit['file']['libraryId'], 'old');
            removed = true;
          }
        } else {
          requests.add(payload['itemId'] as String);
          if (requests.length == 1) {
            return http.Response('{}', 503);
          }
        }
        return http.Response(
          jsonEncode({
            'attached': [],
            'resources': [
              {
                'attachment': {...file, 'label': currentName, 'providerName': currentName},
                'manageable': true,
                'date': '2026-12-05',
                'sameClass': true,
              },
              if (!removed)
                {
                  'manageable': true,
                  'attachment': {...file, 'libraryId': 'old'},
                  'date': '2026-09-10',
                  'sameClass': false,
                },
              {
                'attachment': {'label': 'Consigne.pdf', 'providerName': 'Consigne.pdf', 'libraryId': 'consigne'},
                'sameClass': false,
              },
              {
                'attachment': {'label': 'Tracer', 'url': 'https://example.org/tracer', 'libraryId': 'link'},
                'sameClass': true,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 200);
    });
    final workspace = _Workspace(AgendaApi(client: client))
      ..store = AgendaStore(db: sqlite3.openInMemory())
      ..session = const Session(origin: 'https://example.invalid', email: 'prof@example.invalid', token: 'test')
      ..ready = true;
    addTearDown(workspace.store.db.close);
    addTearDown(client.close);
    final String scope = workspace.session!.scope;
    final String start = DateTime.now().toUtc().toIso8601String();
    for (final (name, school) in [('Source', 'A'), ('Destination', 'A'), ('Autre collège', 'B')]) {
      workspace.store.edit(scope, name, {'kind': 'lesson', 'title': name, 'start': start, 'schoolId': school}, expectedGeneration: null);
    }
    await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => workspace)], child: const LatteApp()));
    await tester.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      if (finder.evaluate().isEmpty) {
        await tester.scrollUntilVisible(finder, 250, scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(finder.first);
      await tester.pumpAndSettle();
      await tester.tap(finder.first);
      await tester.pumpAndSettle();
    }

    Future<void> press(String text) => tap(find.text(text));
    Future<void> back() => tap(find.bySemanticsLabel('Retour'));
    await press('Source');
    await press('Fichier');
    expect(find.text('Ressources indisponibles'), findsOneWidget);
    await press('Réessayer');
    expect(find.text('Ressources indisponibles'), findsNothing);
    await press('Filtres');
    await press('Même classe ou groupe');
    await press('Filtres');
    expect(find.text('Géométrie.pdf'), findsOneWidget);
    await press('Géométrie.pdf');
    await press('Fichier');
    await tap(find.bySemanticsLabel('Gérer Géométrie.pdf').first);
    await tester.enterText(find.byType(EditableText), 'Construction');
    await tester.pumpAndSettle();
    await press('Renommer');
    expect(find.text('Construction.pdf'), findsOneWidget);
    await tap(find.bySemanticsLabel('Gérer Géométrie.pdf'));
    await press('Supprimer de la bibliothèque');
    await press('Annuler');
    expect(edits, ['rename']);
    await press('Supprimer de la bibliothèque');
    await press('Supprimer');
    expect(edits, ['rename', 'delete']);
    await back();
    await press('Lien');
    await press('Tracer');
    await tap(find.bySemanticsLabel('Copier').first);
    final attachments = workspace.eventClipboard.value!.blocks.first['attachments'] as List<Json>;
    expect(attachments.map((r) => r['libraryId']), ['recent', 'link']);
    expect(attachments.first['label'], 'Construction.pdf');
    await back();
    await press('Abandonner les modifications');
    await press('Autre collège');
    final int beforePaste = workspace.store.get(scope, 'Autre collège')!.generation;
    await tap(find.bySemanticsLabel('Coller').first);
    await press('Coller à la suite');
    await tap(find.text('Collez ces documents PRONOTE dans une séance du même établissement.'));
    await tap(find.bySemanticsLabel('Coller').first);
    await press('Coller, remplacer et envoyer');
    await tap(find.text('Collez ces documents PRONOTE dans une séance du même établissement.'));
    expect(workspace.store.get(scope, 'Autre collège')!.generation, beforePaste);
    await back();
    await press('Destination');
    await tap(find.bySemanticsLabel('Coller').first);
    await press('Coller et remplacer');
    await tap(find.bySemanticsLabel('Copier').first);
    expect(workspace.eventClipboard.value!.blocks.first['attachments'], attachments);
    expect(requests, ['Source', 'Source']);
    await press('Ajouter un devoir');
    expect(tester.getTopLeft(find.text('Lien').last).dy, tester.getTopLeft(find.text('Fichier').last).dy);
    await tap(find.text('Fichier').last);
    await press('Sélection multiple');
    await press('Construction.pdf');
    await press('Consigne.pdf');
    await press('Joindre la sélection (2)');
    final FilePickerPlatform device = FilePickerPlatform.instance;
    FilePickerPlatform.instance = _DevicePicker();
    addTearDown(() => FilePickerPlatform.instance = device);
    await tap(find.text('Fichier').last);
    await press('Choisir sur mon appareil');
    await tap(find.bySemanticsLabel('Copier').first);
    final Json homework = workspace.eventClipboard.value!.assignments.single;
    expect(homework['text'], '');
    final List<Json> files = (homework['attachments'] as List).cast<Json>();
    expect(files.map((f) => f['label']), ['Construction.pdf', 'Consigne.pdf', 'Énoncé.txt', 'Annexe.txt']);
    for (final Json file in files.skip(2)) {
      expect(utf8.decode(workspace.store.fileBytes(scope, file['fileId'] as String)!), file['label']);
    }
    await press('Enregistrer');
    final Json saved = workspace.store.get(scope, 'Destination')!.data;
    expect((saved['assignments'] as List).single['attachments'], homework['attachments']);
    expect(saved['attachments'], attachments);
    expect(tester.takeException(), isNull);
  });
}
