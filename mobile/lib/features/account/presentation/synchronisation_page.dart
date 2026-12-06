import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/journal/domain/journal_status.dart';
import 'package:cafe_latte/features/journal/presentation/journal_conflicts.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/sign_in/presentation/login_page.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Pending changes and version conflicts of the open notebook.
class SynchronisationPage extends ConsumerWidget {
  /// Opens synchronization for the current session.
  const SynchronisationPage({super.key});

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
    return SubPage(
      title: translations.account.synchronisation,
      children: [
        // Versions to choose between come first: they wait for the teacher before the notebook can sync again.
        for (final e in w.entries.where((e) => e.conflict != null)) ...[
          PaperPanel(
            border: context.palette.caramel,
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
                    color: context.palette.paper,
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: context.palette.espresso,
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
          const SizedBox(height: 16),
        ],
        if (!s.local)
          PaperPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  w.pending == 0 ? translations.account.noPendingChanges : translations.account.pendingChanges(n: w.pending),
                  style: TextStyle(color: context.palette.muted),
                ),
                if (w.notice != null) Text(w.notice!),
                if (journal.notice != null) Text(journal.notice!),
                if (journal.conflicts.isNotEmpty) const JournalConflictLink(),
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
      ],
    );
  }
}
