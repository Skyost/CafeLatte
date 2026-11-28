import 'package:cafe_latte/core/diagnostics/diagnostics.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/agenda/domain/agenda_range.dart';
import 'package:cafe_latte/features/backup/presentation/backup_panel.dart';
import 'package:cafe_latte/features/device_calendar/presentation/device_calendar_setting.dart';
import 'package:cafe_latte/features/holidays/presentation/calendar_settings.dart';
import 'package:cafe_latte/features/journal/domain/journal_status.dart';
import 'package:cafe_latte/features/journal/presentation/journal_conflicts.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/school/presentation/teacher_portal.dart';
import 'package:cafe_latte/features/sign_in/presentation/instance_settings.dart';
import 'package:cafe_latte/features/sign_in/presentation/login_page.dart';
import 'package:cafe_latte/features/subscription/presentation/subscription_panel.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Account, device preferences, synchronization and backups of the open notebook.
class AccountPage extends ConsumerWidget {
  /// Creates the account page.
  const AccountPage({super.key});

  /// Summarizes one version of an entry for the conflict dialog.
  String describe(Json data, bool deleted) {
    if (deleted) {
      return translations.account.deletedEntry;
    }
    return [
      data['title'],
      data['start'],
      data['end'],
      data['group'],
      data['url'],
      data['location'],
      data['content'],
      data['homework'],
      if (data['todos'] is List)
        for (final t in data['todos'] as List<dynamic>) '${t['done'] == true ? '✓' : '□'} ${t['text']}',
      if (data['layout'] != null) data['layout'].toString(),
      if (data['reminderMinutes'] != null) translations.account.reminderMinutes(reminderMinutes: data['reminderMinutes'] as Object),
      if (data['done'] == true) translations.common.done,
    ].whereType<String>().where((s) => s.isNotEmpty).join('\n');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Workspace w = ref.watch(workspaceProvider);
    final JournalStatus journal = ref.watch(journalStatusProvider);
    final Session? s = w.session;
    if (s == null) {
      return const SizedBox.shrink();
    }

    /// Close the notebook, then go back to the welcome screen or straight to the sign-in form when [signIn].
    Future<void> leave({bool signIn = false}) async {
      try {
        await w.close();
        if (context.mounted && signIn) {
          await Navigator.pushReplacement(
            context,
            MaterialPageRoute<void>(builder: (_) => const LoginPage()),
          );
        } else if (context.mounted) {
          Navigator.pop(context);
        }
      } catch (e) {
        if (context.mounted) {
          feedback(context, message(e));
        }
      }
    }

    const label = TextStyle(fontWeight: FontWeight.w600);
    return SubPage(
      title: translations.common.myAccount,
      children: [
        // The same green identity card as the web account page.
        DecoratedBox(
          decoration: BoxDecoration(
            color: espresso,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xff452e20),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(FLucideIcons.bookOpen, color: caramel),
                ),
                const SizedBox(height: 14),
                Text(
                  s.local ? translations.account.localNotebook : translations.account.syncedNotebook,
                  style: display.copyWith(fontSize: 28, color: cream),
                ),
                const SizedBox(height: 4),
                Text(
                  s.local ? translations.account.savedOnDevice : s.email,
                  style: const TextStyle(color: Color(0xffeddfd0)),
                ),
                if (!s.local)
                  Text(
                    s.origin,
                    style: const TextStyle(color: Color(0xffeddfd0)),
                  ),
                const SizedBox(height: 16),
                FButton(
                  variant: FButtonVariant.secondary,
                  mainAxisSize: MainAxisSize.min,
                  onPress: w.syncing ? null : leave,
                  prefix: const Icon(FLucideIcons.logOut),
                  child: Text(
                    s.local ? translations.account.closeLocalNotebook : translations.account.signOut,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (!s.local)
          SubscriptionPanel(
            key: ObjectKey(s),
            session: s,
            apiKey: SubscriptionPanel.keyFor(s),
          ),
        const BackupPanel(),
        const SizedBox(height: 16),
        PaperPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CardTitle(text: translations.account.onThisDevice, icon: FLucideIcons.hardDrive),
              const SizedBox(height: 14),
              const InstanceSetting(),
              if (s.local || w.preferredInstance != s.origin) ...[
                const SizedBox(height: 8),
                FButton(
                  variant: FButtonVariant.outline,
                  onPress: w.syncing ? null : () => leave(signIn: true),
                  child: Text(translations.account.signInToServer),
                ),
              ],
              const SizedBox(height: 18),
              Text(translations.common.agendaView, style: label),
              Text(
                translations.account.agendaViewHint,
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 8),
              Segmented<bool>(
                label: translations.common.agendaView,
                values: {false: translations.common.day, true: translations.common.week},
                value: ref.watch(weeklyAgendaProvider),
                onChanged: (weekly) => ref.read(weeklyAgendaProvider.notifier).choose(weekly: weekly),
              ),
              const SizedBox(height: 18),
              const CalendarSettings(),
              const SizedBox(height: 18),
              DeviceCalendarSetting(key: ValueKey(s.scope)),
              const SizedBox(height: 18),
              Text(translations.account.reminders, style: label),
              Text(
                translations.account.remindersHint,
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 8),
              FButton(
                variant: FButtonVariant.outline,
                mainAxisSize: MainAxisSize.min,
                prefix: const Icon(FLucideIcons.bell),
                onPress: () async {
                  try {
                    final bool granted = await w.reminders.requestPermission();
                    await w.reminders.refresh(s.scope, w.entries);
                    if (context.mounted) {
                      feedback(
                        context,
                        granted ? translations.account.remindersAllowed : translations.account.allowNotifications,
                      );
                    }
                  } catch (_) {
                    if (context.mounted) {
                      feedback(
                        context,
                        translations.account.checkPermissions,
                      );
                    }
                  }
                },
                child: Text(translations.account.allowReminders),
              ),
              const SizedBox(height: 18),
              Text(translations.account.errorReports, style: label),
              Text(diagnosticsNotice, style: const TextStyle(color: muted)),
            ],
          ),
        ),
        if (!s.local) ...[
          const SizedBox(height: 16),
          PaperPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CardTitle(
                  text: translations.account.synchronisation,
                  icon: FLucideIcons.refreshCw,
                ),
                const SizedBox(height: 8),
                Text(
                  w.pending == 0 ? translations.account.noPendingChanges : translations.account.pendingChanges(n: w.pending),
                  style: const TextStyle(color: muted),
                ),
                if (w.notice != null) Text(w.notice!),
                if (journal.notice != null) Text(journal.notice!),
                if (journal.conflicts.isNotEmpty)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: JournalConflictLink(),
                  ),
                const SizedBox(height: 14),
                FButton(
                  onPress: w.syncing ? null : w.sync,
                  prefix: w.syncing
                      ? const FCircularProgress(
                          size: FCircularProgressSizeVariant.sm,
                        )
                      : const Icon(FLucideIcons.refreshCw),
                  child: Text(
                    w.syncing ? translations.account.synchronising : translations.account.syncNow,
                  ),
                ),
                const SizedBox(height: 6),
                FButton(
                  variant: FButtonVariant.ghost,
                  onPress: w.syncing
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LoginPage(
                              initialInstance: s.origin,
                              initialEmail: s.email,
                              reconnect: true,
                            ),
                          ),
                        ),
                  // This action renews the notebook session. PRONOTE pairing has a separate control.
                  child: Text(translations.account.reconnectToServer),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PaperPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CardTitle(text: 'PRONOTE', icon: FLucideIcons.school),
                const SizedBox(height: 8),
                Text(
                  translations.account.schoolsHint,
                  style: const TextStyle(color: muted),
                ),
                const SizedBox(height: 12),
                FButton(
                  variant: FButtonVariant.outline,
                  mainAxisSize: MainAxisSize.min,
                  suffix: const Icon(FLucideIcons.arrowRight),
                  onPress: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const TeacherPortal(),
                    ),
                  ),
                  child: Text(translations.common.openPronote),
                ),
              ],
            ),
          ),
        ],
        for (final e in w.entries.where((e) => e.conflict != null)) ...[
          const SizedBox(height: 16),
          PaperPanel(
            border: caramel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CardTitle(
                  text: translations.account.twoVersionsOf(title: e.title),
                  icon: FLucideIcons.triangleAlert,
                ),
                const SizedBox(height: 12),
                for (final (title, text) in [
                  (translations.account.onThisPhone, describe(e.data, e.deleted)),
                  (
                    translations.account.onTheServer,
                    describe(e.conflict!['data'] as Json, e.conflict!['deleted'] as bool),
                  ),
                ]) ...[
                  PaperPanel(
                    color: paper,
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: espresso,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(text),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                for (final useLocal in [true, false])
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: FButton(
                      variant: useLocal ? FButtonVariant.primary : FButtonVariant.outline,
                      onPress: w.syncing
                          ? null
                          : () {
                              try {
                                w.resolve(e, useLocal);
                              } catch (error) {
                                feedback(context, message(error));
                              }
                            },
                      child: Text(
                        useLocal ? translations.account.keepPhoneVersion : translations.account.keepServerVersion,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
