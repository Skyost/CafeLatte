import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/progress_dialog.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/journal/domain/journal_status.dart';
import 'package:cafe_latte/features/journal/presentation/journal_conflicts.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/sign_in/presentation/login_page.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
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
      data['lessonTitle'],
      lessonBody(data),
      for (final assignment in courseAssignments(data)) assignment.text,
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
                const SizedBox(height: LatteSpace.md),
                for (final (title, text) in [
                  (translations.account.onThisPhone, describe(e.data, e.deleted)),
                  (
                    translations.account.onTheServer,
                    describe(e.conflict!['data'] as Json, e.conflict!['deleted'] as bool),
                  ),
                ]) ...[
                  VersionPanel(title: title, children: [Text(text)]),
                  const SizedBox(height: LatteSpace.sm),
                ],
                for (final useLocal in [true, false])
                  Padding(
                    padding: const EdgeInsets.only(top: LatteSpace.sm),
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
                      child: Flexible(child: Text(useLocal ? translations.account.keepPhoneVersion : translations.account.keepServerVersion, textAlign: .center)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: LatteSpace.lg),
        ],
        for (final copy in w.store.annualCopies(s.scope)) ...[
          _AnnualCopyPanel(copy: copy, text: describe(copy.data, false), workspace: w, session: s),
          const SizedBox(height: LatteSpace.lg),
        ],
        if (!s.local)
          for (final notice in [w.notice, journal.notice].nonNulls)
            Padding(
              padding: const EdgeInsets.only(bottom: LatteSpace.lg),
              child: NotebookAlert(notice, icon: FLucideIcons.info),
            ),
        if (!s.local)
          PaperPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  w.pending == 0 ? translations.account.noPendingChanges : translations.account.pendingChanges(n: w.pending),
                  style: TextStyle(color: context.palette.muted),
                ),
                if (journal.conflicts.isNotEmpty) const JournalConflictLink(),
                const SizedBox(height: LatteSpace.lg),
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
                const SizedBox(height: LatteSpace.sm),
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

/// Recover a pending edit without ever changing the deleted agenda entry.
class _AnnualCopyPanel extends StatelessWidget {
  /// Display the reviewed version with actions bound to the open account.
  const _AnnualCopyPanel({required this.copy, required this.text, required this.workspace, required this.session});

  /// Offline version of the expired entry.
  final Entry copy;

  /// Plain text available even when a remote attachment is unavailable.
  final String text;

  /// Owner of the local cache.
  final Workspace workspace;

  /// Session at the time the copy was displayed.
  final Session session;

  /// Export a portable archive, including the files available to this notebook.
  Future<void> _export(BuildContext context) async {
    try {
      final Uint8List bytes = await runWithProgress(
        context,
        label: translations.backup.preparingBackup,
        task: () => workspace.exportNotebook([copy]),
      );
      if (context.mounted && workspace.session == session) {
        await FilePicker.saveFile(fileName: 'cafe-latte-${copy.id}.json', bytes: bytes, mimeType: 'application/json');
      }
    } catch (error) {
      if (context.mounted) {
        feedback(context, message(error));
      }
    }
  }

  /// Copy all text blocks and assignments to another application.
  Future<void> _copyText(BuildContext context) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) {
        feedback(context, translations.backup.textCopied);
      }
    } catch (error) {
      if (context.mounted) {
        feedback(context, message(error));
      }
    }
  }

  /// Ask before erasing the last local version.
  Future<void> _discard(BuildContext context) async {
    if (await confirmAction(context, title: translations.backup.discardCopyTitle, text: copy.title, confirm: translations.backup.discardCopy)) {
      workspace.discardAnnualCopy(copy, session);
    }
  }

  @override
  Widget build(BuildContext context) => PaperPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardTitle(text: translations.backup.annualCopies, icon: FLucideIcons.archive),
        const SizedBox(height: LatteSpace.md),
        Text(translations.backup.annualCopyHint),
        const SizedBox(height: LatteSpace.md),
        VersionPanel(title: translations.account.onThisPhone, children: [Text(text)]),
        const SizedBox(height: LatteSpace.md),
        FButton(onPress: () => _copyText(context), child: Text(translations.backup.copyText)),
        const SizedBox(height: LatteSpace.sm),
        FButton(variant: FButtonVariant.outline, onPress: () => _export(context), child: Text(translations.backup.save)),
        FButton(
          variant: FButtonVariant.ghost,
          onPress: () => _discard(context),
          child: Flexible(child: Text(translations.backup.discardCopy)),
        ),
      ],
    ),
  );
}
