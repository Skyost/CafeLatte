import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/reminders/domain/reminder_scheduler.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

/// The reminders setting: a button to allow notifications, or a confirmation once the phone allows them.
class ReminderPermission extends ConsumerStatefulWidget {
  /// Creates the setting for the notebook of [scope].
  const ReminderPermission({super.key, required this.scope});

  /// Notebook whose reminders are scheduled once notifications are allowed.
  final String scope;

  @override
  ConsumerState<ReminderPermission> createState() => _ReminderPermissionState();
}

class _ReminderPermissionState extends ConsumerState<ReminderPermission> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(reminderSchedulerProvider).checkPermission());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The permission may have changed in the phone settings while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(reminderSchedulerProvider).checkPermission();
    }
  }

  /// Asks for the permission, then schedules the reminders of the notebook.
  Future<void> allow() async {
    final Workspace w = ref.read(workspaceProvider);
    try {
      final bool granted = await w.reminders.requestPermission();
      await w.reminders.refresh(widget.scope, w.entries);
      if (mounted && !granted) {
        feedback(context, translations.account.allowNotifications);
      }
    } catch (_) {
      if (mounted) {
        feedback(context, translations.account.checkPermissions);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool allowed = ref.watch(reminderSchedulerProvider.select((r) => r.allowed)) ?? false;
    return SettingPanel(
      title: translations.account.remindersTitle,
      hint: translations.account.remindersHint,
      children: [
        if (allowed)
          Text('${translations.account.remindersOn} ${translations.account.remindersOnHint}')
        else
          FButton(
            variant: FButtonVariant.outline,
            prefix: const Icon(FLucideIcons.bell),
            onPress: allow,
            child: Flexible(child: Text(translations.account.allowReminders)),
          ),
      ],
    );
  }
}
