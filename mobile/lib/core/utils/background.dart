import 'dart:developer';

/// Starts [task] without waiting for it, and logs its failure instead of losing it.
///
/// Reserved for work that must not hold up the interface, such as a synchronization started after an edit.
void runInBackground(Future<void> Function() task, {required String name}) {
  task().catchError((Object error, StackTrace stackTrace) {
    log('Background task failed', name: 'cafe_latte.$name', error: error, stackTrace: stackTrace);
  });
}
