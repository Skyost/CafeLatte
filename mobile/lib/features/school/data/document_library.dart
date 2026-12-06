import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';

/// Reads a lesson's catalogue or changes one resource in the same teacher account.
typedef LibraryAccess = Future<Json> Function([LibraryEdit? edit]);

/// An edit is compared against the resource originally displayed to the teacher.
class LibraryEdit {
  /// A missing [name] requests deletion.
  const LibraryEdit(this.file, {this.name, this.confirmation});

  /// ID, previous label and address of the original selection.
  final Json file;

  /// Complete replacement name including the preserved file extension.
  final String? name;

  /// Specific extra warning that the teacher accepted, if requested by PRONOTE.
  final String? confirmation;

  /// Serializes only the selected operation, never an entire journal.
  Json toJson() => {'operation': name == null ? 'delete' : 'rename', 'file': file, 'name': ?name, 'confirmation': ?confirmation};

  /// Updates matching references in the open draft without touching namesakes.
  void updateDraft(List<Json> files, List<Json> attached) {
    final List<Json> matches = attached.where(_sameSource).toList();
    final bool legacyIdentified = matches.length == 1 && matches.single['libraryId'] == file['libraryId'];
    for (int i = files.length - 1; i >= 0; i--) {
      final Json row = files[i];
      final bool same = row['libraryId'] != null ? row['libraryId'] == file['libraryId'] : legacyIdentified && _sameSource(row);
      if (!same) {
        continue;
      }
      if (name == null) {
        files.removeAt(i);
      } else {
        files[i] = {...file, 'label': name, if (file['providerName'] != null) 'providerName': name};
      }
    }
  }

  /// Matches an older import when the name and source both agree.
  bool _sameSource(Json row) => row['label'] == file['label'] && row['url'] == file['url'] && row['providerName'] == file['providerName'];
}

/// Loads only the linked teacher's document metadata for the chosen lesson.
Future<Json> readDocumentLibrary(Workspace workspace, String itemId, [LibraryEdit? edit]) async {
  final Session session = workspace.session!;
  final Json result = await workspace.api.call(session.origin, 'integrations/teacher', token: session.token, method: 'POST', body: {'action': 'library', 'itemId': itemId, 'edit': ?edit?.toJson()});
  if (workspace.session != session) {
    throw FormatException(translations.common.notebookChanged);
  }
  return result;
}
