import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/reminders/domain/reminder_scheduler.dart';

/// A reminder scheduler that leaves the phone notifications untouched, for tests without a platform.
class SilentReminderScheduler extends ReminderScheduler {
  @override
  Future<void> refresh(String scope, List<Entry> entries) async {}
}
