import 'package:cafe_latte/core/diagnostics/diagnostics.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/navigation_tile.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/account/presentation/account_page.dart';
import 'package:cafe_latte/features/account/presentation/synchronisation_page.dart';
import 'package:cafe_latte/features/agenda/domain/agenda_range.dart';
import 'package:cafe_latte/features/appearance/presentation/theme_setting.dart';
import 'package:cafe_latte/features/backup/presentation/backup_panel.dart';
import 'package:cafe_latte/features/device_calendar/presentation/device_calendar_setting.dart';
import 'package:cafe_latte/features/holidays/presentation/calendar_settings.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/reminders/presentation/reminder_permission.dart';
import 'package:cafe_latte/features/school/presentation/teacher_portal.dart';
import 'package:cafe_latte/features/sign_in/presentation/instance_settings.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Device preferences and destinations for managing the open notebook.
class SettingsPage extends ConsumerWidget {
  /// Creates the settings index available from every home tab.
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Session? session = ref.watch(workspaceProvider.select((w) => w.session));
    final Widget device = _DevicePreferences(hasNotebook: session != null);
    final Widget? notebook = session == null ? null : _NotebookPreferences(session: session);
    return SubPage(
      title: translations.settings.title,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final bool sideBySide = notebook != null && box.maxWidth >= MediaQuery.textScalerOf(context).scale(720);
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: sideBySide ? 1000 : 560),
                child: sideBySide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 24,
                        children: [
                          Expanded(child: device),
                          Expanded(child: notebook),
                        ],
                      )
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 22, children: [device, ?notebook]),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Opens one preferences page above the settings index.
void _open(BuildContext context, Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

/// Preferences stored on the device, including those available before sign-in.
class _DevicePreferences extends StatelessWidget {
  /// Creates the device group for the current notebook state.
  const _DevicePreferences({required this.hasNotebook});

  /// Whether notebook-specific reminder settings are available.
  final bool hasNotebook;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ServiceHeading(text: translations.account.onThisDevice, first: true),
      const PaperPanel(child: ThemeSetting()),
      const SizedBox(height: LatteSpace.sm),
      FTileGroup(
        children: [
          NavigationTile(icon: FLucideIcons.calendarDays, title: translations.settings.calendars, onPress: () => _open(context, const _CalendarPage())),
          if (hasNotebook) NavigationTile(icon: FLucideIcons.bell, title: translations.account.reminders, onPress: () => _open(context, const ReminderSettingsPage())),
          NavigationTile(
            icon: FLucideIcons.info,
            title: translations.account.errorReports,
            onPress: () => _open(
              context,
              SubPage(
                title: translations.account.errorReports,
                children: [PaperPanel(child: Text(diagnosticsNotice))],
              ),
            ),
          ),
        ],
      ),
      if (!hasNotebook) ...[const SizedBox(height: LatteSpace.sm), const InstanceSetting()],
    ],
  );
}

/// Account and data destinations offered by the open notebook.
class _NotebookPreferences extends StatelessWidget {
  /// Creates the notebook group for the open session.
  const _NotebookPreferences({required this.session});

  /// Session whose account, backups and remote services are available.
  final Session session;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ServiceHeading(text: translations.settings.notebook, first: true),
      FTileGroup(
        children: [
          NavigationTile(
            icon: FLucideIcons.circleUser,
            title: translations.common.myAccount,
            subtitle: session.local ? translations.account.localNotebook : session.email,
            onPress: () => _open(context, const AccountPage()),
          ),
          if (!session.local) ...[
            NavigationTile(icon: FLucideIcons.refreshCw, title: translations.account.synchronisation, onPress: () => _open(context, const SynchronisationPage())),
            NavigationTile(icon: FLucideIcons.school, title: 'PRONOTE', onPress: () => _open(context, const TeacherPortal())),
          ],
          NavigationTile(
            icon: FLucideIcons.archive,
            title: translations.backup.title,
            onPress: () => _open(context, SubPage(title: translations.backup.title, children: const [BackupPanel()])),
          ),
        ],
      ),
    ],
  );
}

/// Notification permissions of the notebook currently open on this device.
class ReminderSettingsPage extends ConsumerWidget {
  /// Opens reminders directly from settings or a permission warning.
  const ReminderSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? scope = ref.watch(workspaceProvider.select((w) => w.session?.scope));
    return SubPage(
      title: translations.account.reminders,
      children: [if (scope != null) PaperPanel(child: ReminderPermission(scope: scope))],
    );
  }
}

/// Agenda presentation, school holidays and the device calendar for this notebook.
class _CalendarPage extends ConsumerWidget {
  /// Creates the calendar preferences.
  const _CalendarPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? scope = ref.watch(workspaceProvider.select((w) => w.session?.scope));
    return SubPage(
      title: translations.settings.calendars,
      children: [
        PaperPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(translations.common.agendaView, style: context.theme.typography.body.md.copyWith(fontWeight: LatteWeight.semibold)),
              Text(translations.account.agendaViewHint),
              const SizedBox(height: LatteSpace.sm),
              Segmented<bool>(
                expand: true,
                minimumChoiceWidth: 90,
                label: translations.common.agendaView,
                values: {false: translations.common.day, true: translations.common.week},
                value: ref.watch(weeklyAgendaProvider),
                onChanged: (weekly) => ref.read(weeklyAgendaProvider.notifier).choose(weekly: weekly),
              ),
            ],
          ),
        ),
        const SizedBox(height: LatteSpace.md),
        const CalendarSettings(),
        const SizedBox(height: LatteSpace.md),
        if (scope != null) PaperPanel(child: DeviceCalendarSetting(key: ValueKey(scope))),
      ],
    );
  }
}
