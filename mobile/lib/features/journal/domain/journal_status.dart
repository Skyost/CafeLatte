import 'package:cafe_latte/features/journal/data/journal_conflict.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

/// State of the PRONOTE journal of the open notebook.
final journalStatusProvider = ChangeNotifierProvider<JournalStatus>(
  // Read once: the workspace owns this notifier, which must not be disposed when the workspace changes.
  (ref) => ref.read(workspaceProvider).journal,
);

/// Outcome of the last PRONOTE journal synchronization.
class JournalStatus extends ChangeNotifier {
  /// Lessons whose PRONOTE version differs from the notebook.
  List<JournalConflict> conflicts = const [];

  /// Identifies the whole reviewed list. Older instances only support individual choices.
  String? version;

  /// Why the last synchronization with PRONOTE failed.
  String? notice;

  /// Records the conflicts returned by a successful synchronization.
  void report(List<JournalConflict> found, {String? version}) {
    conflicts = List.unmodifiable(found);
    this.version = version;
    notice = null;
    notifyListeners();
  }

  /// Records that PRONOTE could not be reached, keeping the known conflicts.
  void fail(String message) {
    version = null;
    notice = message;
    notifyListeners();
  }

  /// Forgets the state of the previous notebook.
  void clear() {
    conflicts = const [];
    version = null;
    notice = null;
    notifyListeners();
  }
}
