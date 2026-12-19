import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/finder_checks.dart';
import '../../../support/local_app.dart';
import '../../../support/silent_reminders.dart';

/// Reminders whose permission the test sets, as the phone settings would.
class _Permission extends SilentReminderScheduler {
  /// What the phone answers when asked about notifications.
  bool granted = false;

  @override
  Future<void> checkPermission() async {
    allowed = granted;
    notifyListeners();
  }
}

void main() {
  setUpAll(prepareLocalApp);

  testWidgets('une fois les rappels autorisés, le bouton laisse place à une confirmation', (tester) async {
    final reminders = _Permission();
    await pumpLocalApp(tester, LocalTestWorkspace(reminders: reminders));
    await openSettings(tester);
    await tester.tap(find.text('Rappels'));
    await tester.pumpAndSettle();
    check(find.text('Autoriser les rappels')).findsOne();

    // Allowed later in the phone settings, then back to the app.
    reminders.granted = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    check(find.text('Autoriser les rappels')).findsNothing();
    check(find.textContaining('Autorisés sur ce téléphone')).findsOne();
  });
}
