import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/lesson_parts.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';

/// Reads a lesson's catalogue or changes one resource in the same teacher account.
typedef LibraryAccess = Future<DocumentLibrary> Function([LibraryEdit? edit]);

/// Documents of the teacher's PRONOTE library, as read for one lesson.
extension type DocumentLibrary(Json json) implements Json {
  /// Resources the teacher can attach, newest first.
  List<LibraryResource> get resources => (json['resources'] as List<dynamic>? ?? []).cast<LibraryResource>();

  /// Documents already attached to the lesson in PRONOTE.
  List<LessonFile> get attached => (json['attached'] as List<dynamic>? ?? []).cast<LessonFile>();

  /// Extra warning that PRONOTE asks the teacher to accept before an edit.
  String? get confirmation => json['confirmation'] as String?;
}

/// One resource of the library, with where it was used before.
extension type LibraryResource(Json json) implements Json {
  /// Document as it would be attached to the lesson.
  LessonFile get attachment => LessonFile(json['attachment'] as Json);

  /// Day of its last use, written as YYYY-MM-DD.
  String? get date => json['date'] as String?;

  /// Whether it was used with the same class.
  bool get sameClass => json['sameClass'] == true;

  /// Whether it was used in the same subject.
  bool get sameSubject => json['sameSubject'] == true;

  /// Whether it comes from a progression rather than a lesson.
  bool get progression => json['progression'] == true;

  /// Whether the teacher can rename or delete it.
  bool get manageable => json['manageable'] == true;
}

/// An edit is compared against the resource originally displayed to the teacher.
class LibraryEdit {
  /// A missing [name] requests deletion.
  const LibraryEdit(this.file, {this.name, this.confirmation});

  /// ID, previous label and address of the original selection.
  final LessonFile file;

  /// Complete replacement name including the preserved file extension.
  final String? name;

  /// Specific extra warning that the teacher accepted, if requested by PRONOTE.
  final String? confirmation;

  /// Serializes only the selected operation, never an entire journal.
  Json toJson() => {'operation': name == null ? 'delete' : 'rename', 'file': file, 'name': ?name, 'confirmation': ?confirmation};

  /// Updates matching references in the open draft without touching namesakes.
  void updateDraft(List<LessonFile> files, List<LessonFile> attached) {
    final List<LessonFile> matches = attached.where(_sameSource).toList();
    final bool legacyIdentified = matches.length == 1 && matches.single.libraryId == file.libraryId;
    for (int i = files.length - 1; i >= 0; i--) {
      final LessonFile row = files[i];
      final bool same = row.libraryId != null ? row.libraryId == file.libraryId : legacyIdentified && _sameSource(row);
      if (!same) {
        continue;
      }
      if (name == null) {
        files.removeAt(i);
      } else {
        files[i] = LessonFile({...file, 'label': name, if (file.providerName != null) 'providerName': name});
      }
    }
  }

  /// Matches an older import when the name and source both agree.
  bool _sameSource(LessonFile row) => row.label == file.label && row.url == file.url && row.providerName == file.providerName;
}

/// Loads only the linked teacher's document metadata for the chosen lesson.
Future<DocumentLibrary> readDocumentLibrary(Workspace workspace, String itemId, [LibraryEdit? edit]) async {
  final Session session = workspace.session!;
  final Json result = await workspace.api.call(session.origin, 'integrations/teacher', token: session.token, method: 'POST', body: {'action': 'library', 'itemId': itemId, 'edit': ?edit?.toJson()});
  if (workspace.session != session) {
    throw FormatException(translations.common.notebookChanged);
  }
  return DocumentLibrary(result);
}
