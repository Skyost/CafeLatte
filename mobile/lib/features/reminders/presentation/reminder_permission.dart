import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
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
    final LattePalette palette = context.palette;
    final bool allowed = ref.watch(reminderSchedulerProvider.select((r) => r.allowed)) ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(translations.account.remindersHint, style: TextStyle(color: palette.muted)),
        const SizedBox(height: LatteSpace.sm),
        if (allowed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(FLucideIcons.bellRing, size: 18, color: palette.vacationMark),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      translations.account.remindersOn,
                      style: TextStyle(color: palette.vacationMark, fontWeight: LatteWeight.semibold),
                    ),
                    Text(
                      translations.account.remindersOnHint,
                      style: TextStyle(color: palette.muted, fontSize: LatteTextSize.sm),
                    ),
                  ],
                ),
              ),
            ],
          )
        else
          FButton(
            variant: FButtonVariant.outline,
            mainAxisSize: MainAxisSize.min,
            prefix: const Icon(FLucideIcons.bell),
            onPress: allow,
            child: Flexible(child: Text(translations.account.allowReminders)),
          ),
      ],
    );
  }
}
