import 'dart:async';

import 'package:cafe_latte/features/device_calendar/data/device_calendar.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Copy of the open notebook in the phone calendar.
final deviceCalendarSyncProvider = ChangeNotifierProvider<DeviceCalendarSync>(
  // Read once: the workspace owns this notifier, which must not be disposed when the workspace changes.
  (ref) => ref.read(workspaceProvider).calendarSync,
);

/// Runs the copies to the phone calendar one at a time, merging the requests made meanwhile.
class DeviceCalendarSync extends ChangeNotifier {
  /// Creates the coordinator of [calendar].
  DeviceCalendarSync({required this.calendar});

  /// Phone calendar copy of the notebook entries.
  final DeviceCalendar calendar;

  /// Notebooks waiting for a copy, and whether a failed copy must be repaired.
  final Map<String, bool> _requests = {};

  Completer<void>? _drained;

  /// Whether the phone calendar is being updated.
  bool updating = false;

  /// Entry kinds copied for a notebook.
  Set<String> selection(String scope) => calendar.selection(scope);

  /// Failure of the last copy of a notebook, which can be retried.
  String? warning(String scope) => calendar.warning(scope);

  /// Remembers the chosen kinds before asking the phone, so that an interrupted copy can resume.
  Future<void> choose(String scope, Set<String> kinds) async {
    final bool repair = setEquals(calendar.selection(scope), kinds) || calendar.warning(scope) != null;
    calendar.setSelection(scope, kinds);
    notifyListeners();
    await refresh(scope, retry: repair);
  }

  /// Wait for outstanding copies, then clear the exported events for just this notebook.
  Future<bool> erase(String scope) async {
    await _drained?.future;
    await choose(scope, {});
    final bool complete = calendar.warning(scope) == null;
    calendar.store.db.execute('DELETE FROM phone_calendar_events WHERE scope=?', [scope]);
    return complete;
  }

  /// Copies the notebook of [scope] when it changed, or again when [retry] is set.
  Future<void> refresh(String? scope, {bool retry = false}) async {
    if (scope == null || (!updating && !retry && !calendar.needsSync(scope))) {
      return;
    }
    _requests[scope] = retry || _requests[scope] == true;
    if (updating) {
      return;
    }
    _drained = Completer<void>();
    updating = true;
    notifyListeners();
    try {
      while (_requests.isNotEmpty) {
        final String next = _requests.keys.first;
        await calendar.sync(next, retry: _requests.remove(next) ?? false);
      }
    } finally {
      _drained!.complete();
      _drained = null;
      updating = false;
      notifyListeners();
    }
  }
}
