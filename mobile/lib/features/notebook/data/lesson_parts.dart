import 'package:cafe_latte/core/utils/json.dart';

/// A document attached to a lesson or a homework: a stored file, a link or a school library resource.
/// It keeps its stored form, which the web notebook and PRONOTE share, and the editor changes it in place.
extension type LessonFile(Json json) implements Json {
  /// Name shown for the document.
  String get label => json['label'] as String? ?? '';
  set label(String value) => json['label'] = value;

  /// Address of a link, absent for a file.
  String? get url => json['url'] as String?;
  set url(String? value) => json['url'] = value;

  /// Identifier of a file stored with the notebook.
  String? get fileId => json['fileId'] as String?;

  /// Name of the document in the school library, for a resource coming from PRONOTE.
  String? get providerName => json['providerName'] as String?;

  /// Identifier of the resource in the school library.
  String? get libraryId => json['libraryId'] as String?;
}

/// A homework given during a lesson, with its due day and its documents.
extension type Assignment(Json json) implements Json {
  /// A new empty homework.
  Assignment.empty() : json = {'text': '', 'attachments': <LessonFile>[]};

  /// Instructions given to the students.
  String get text => json['text'] as String? ?? '';
  set text(String value) => json['text'] = value;

  /// Due day, written as dd/MM/yyyy, or null when the homework has none.
  String? get due => json['due'] as String?;
  set due(String? value) => json['due'] = value;

  /// Documents given with the homework.
  List<LessonFile> get attachments => (json['attachments'] as List<dynamic>).cast<LessonFile>();
}
