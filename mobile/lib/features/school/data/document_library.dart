import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';

/// Loads only the linked teacher's document metadata for the chosen lesson.
Future<Json> readDocumentLibrary(Workspace workspace, String itemId) async {
  final Session session = workspace.session!;
  final Json result = await workspace.api.call(session.origin, 'integrations/teacher', token: session.token, method: 'POST', body: {'action': 'library', 'itemId': itemId});
  if (workspace.session != session) {
    throw FormatException(translations.common.notebookChanged);
  }
  return result;
}
