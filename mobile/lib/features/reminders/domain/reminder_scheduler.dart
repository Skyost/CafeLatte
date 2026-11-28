import 'dart:developer';

import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/reminders/data/reminders.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Reminder scheduling of the open notebook.
final reminderSchedulerProvider = ChangeNotifierProvider<ReminderScheduler>(
  // Read once: the workspace owns this notifier, which must not be disposed when the workspace changes.
  (ref) => ref.read(workspaceProvider).reminders,
);

/// Keeps the phone notifications in line with the reminders of the notebook.
class ReminderScheduler extends ChangeNotifier {
  /// Creates a scheduler, using [reminders] or the phone notification service.
  ReminderScheduler({Reminders? reminders}) : reminders = reminders ?? Reminders();

  /// Phone notification service, which also reports the reminder the user opened.
  final Reminders reminders;

  /// Problem met while scheduling reminders.
  String? warning;

  /// Whether notifications are allowed, or null until the phone has answered.
  bool? allowed;

  /// Asks the user to allow notifications.
  Future<bool> requestPermission() async {
    final bool granted = await reminders.requestPermission();
    allowed = granted;
    notifyListeners();
    return granted;
  }

  /// Reads whether notifications are allowed, which the user may change in the phone settings at any time.
  Future<void> checkPermission() async {
    try {
      allowed = await reminders.permissionGranted();
    } catch (error, stack) {
      allowed = null;
      log('Could not read the notification permission.', name: 'reminders', error: error, stackTrace: stack);
    }
    notifyListeners();
  }

  /// Replaces the scheduled notifications with the reminders of [entries].
  Future<void> refresh(String scope, List<Entry> entries) async {
    try {
      await reminders.refresh(scope, entries);
      warning = null;
    } catch (_) {
      warning = translations.notebook.reminderPermission;
    }
    notifyListeners();
  }
}
