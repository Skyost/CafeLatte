import 'dart:convert';
import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/backup/data/notebook_archive.dart';
import 'package:cafe_latte/features/courses/domain/course_library.dart';
import 'package:cafe_latte/features/courses/domain/course_pdf.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../support/local_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR'));

  test('Undated courses can serve two classes, remain independent and round-trip with their homework files', () async {
    final LocalTestWorkspace notebook = LocalTestWorkspace();
    final LocalTestWorkspace restored = LocalTestWorkspace();
    addTearDown(notebook.store.db.close);
    addTearDown(restored.store.db.close);
    const String first = '00000000-0000-4000-8000-000000000001';
    const String second = '00000000-0000-4000-8000-000000000002';
    const String free = '00000000-0000-4000-8000-000000000003';
    final Uint8List bytes = Uint8List.fromList([97, 98, 99]);
    final String file = sha256.convert(bytes).toString();
    notebook.store.cacheFile('local', file, bytes);
    final Json data = {
      'kind': 'lesson',
      'title': 'Mathématiques',
      'lessonTitle': 'Les fractions',
      'start': '2027-01-11T08:00:00Z',
      'group': '6e A',
      'content': 'Partager une unité.',
      'plannedCategory': 'Cours',
      'assignments': [
        {
          'text': 'Justifier.',
          'attachments': [
            {'label': 'Exercices.pdf', 'fileId': file},
          ],
        },
      ],
    };
    notebook.save(first, data);
    notebook.save(second, {...data, 'group': '6e B', 'start': '2027-01-12T10:00:00Z'});
    notebook.save(free, {'kind': 'course', 'title': 'Angles'});
    expect(libraryRows(notebook.entries, '').map((e) => e.id), [free]);
    final Entry firstCopy = await importCourse(notebook, notebook.store.get('local', first)!);
    final Entry secondCopy = await importCourse(notebook, notebook.store.get('local', second)!);
    expect(secondCopy.id, firstCopy.id);
    expect((await importCourse(notebook, notebook.store.get('local', first)!)).id, firstCopy.id);
    expect(firstCopy.start, isNull);
    expect(courseSessions(notebook.entries)[firstCopy.id]?.map((e) => e.id), [first, second]);
    final List<Entry> library = libraryRows(notebook.entries, '');
    expect(library.map((e) => e.id), [free, firstCopy.id]);
    final Uint8List pdf = await coursePdf('Sixième', library, notebook.entries);
    expect(RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(pdf)), hasLength(1));
    final NotebookArchive archive = NotebookArchive.read(await notebook.exportNotebook(library));
    expect(restored.restoreNotebook(archive, restored.session!), 2);
    expect(restored.restoreNotebook(archive, restored.session!), 0);
    expect(restored.store.fileBytes('local', file), bytes);
    expect(courseSessions(restored.entries), isEmpty);
    expect(restored.store.get('local', firstCopy.id)!.data['plannedCategory'], 'Cours');
  });
}
