import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/school/presentation/teacher_portal.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the teacher portal to renew the connection to [portal]; true when it is renewed for the same session.
Future<bool> reconnectTeacher(
  BuildContext context,
  Workspace workspace,
  String portal,
) async {
  final Session? session = workspace.session;
  if (session == null || session.local) {
    return false;
  }
  final bool? linked = await Navigator.push<bool>(
    context,
    MaterialPageRoute(builder: (_) => TeacherPortal(school: portal)),
  );
  return linked == true && workspace.session == session;
}
