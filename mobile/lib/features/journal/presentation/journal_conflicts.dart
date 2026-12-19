import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/navigation_tile.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/journal/domain/journal_status.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Link to the lessons whose PRONOTE version differs, shared by the agenda and synchronization settings.
class JournalConflictLink extends ConsumerWidget with FTileMixin {
  /// Creates the link.
  const JournalConflictLink({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int count = ref.watch(journalStatusProvider.select((j) => j.conflicts.length));
    return NavigationTile(
      icon: FLucideIcons.gitCompareArrows,
      onPress: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const _JournalConflicts()),
      ),
      title: count == 1 ? translations.journal.compareOne : translations.journal.compareMany(count: count),
    );
  }
}

/// Compares the unresolved lessons in the current notebook.
class _JournalConflicts extends ConsumerWidget {
  const _JournalConflicts();

  /// Keep the reviewed count and version even if synchronization finishes while the dialog is open.
  Future<void> _keepAll(
    BuildContext context,
    Workspace workspace,
    String version,
    int count, {
    required bool useRemote,
  }) async {
    final String source = useRemote ? 'PRONOTE' : translations.common.appName;
    final String effect = useRemote ? translations.journal.confirmRemote : translations.journal.confirmLocal;
    final bool confirmed = await confirmAction(
      context,
      title: translations.journal.confirmAll(source: source, count: count),
      text: '$effect\n\n${translations.journal.confirmScope}',
      confirm: useRemote ? translations.journal.keepPronote : translations.journal.keepCafeLatte,
      destructive: useRemote,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    try {
      await workspace.resolveAllJournals(version, useRemote: useRemote);
      if (context.mounted) {
        feedback(context, translations.journal.resolvedAll(source: source, count: count));
      }
    } catch (e) {
      if (context.mounted) {
        feedback(context, message(e));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Workspace w = ref.watch(workspaceProvider);
    final JournalStatus journal = ref.watch(journalStatusProvider);
    final int count = journal.conflicts.length;
    return SubPage(
      title: translations.journal.title,
      children: [
        if (journal.notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: LatteSpace.lg),
            child: NotebookAlert(journal.notice!, icon: FLucideIcons.info),
          ),
        if (journal.conflicts.isEmpty && journal.notice == null) PaperPanel(child: Text(translations.journal.upToDate)),
        if (journal.version case final String version when count > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: LatteSpace.lg),
            child: PaperPanel(
              color: context.palette.foam,
              child: Column(
                crossAxisAlignment: .stretch,
                children: [
                  CardTitle(
                    text: translations.journal.conflictCount(count: count),
                    icon: FLucideIcons.gitCompareArrows,
                  ),
                  const SizedBox(height: LatteSpace.xs),
                  for (final bool useRemote in [false, true]) ...[
                    const SizedBox(height: LatteSpace.sm),
                    FButton(
                      variant: FButtonVariant.outline,
                      onPress: w.syncing ? null : () => _keepAll(context, w, version, count, useRemote: useRemote),
                      child: Flexible(
                        child: Text(
                          translations.journal.keepAll(source: useRemote ? 'PRONOTE' : translations.common.appName),
                          textAlign: .center,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        for (final conflict in journal.conflicts)
          Padding(
            padding: const EdgeInsets.only(bottom: LatteSpace.lg),
            child: PaperPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CardTitle(
                    text: w.store.get(w.session!.scope, conflict.itemId)?.title ?? translations.common.lesson,
                    icon: FLucideIcons.bookOpen,
                  ),
                  const SizedBox(height: LatteSpace.xs),
                  Text(
                    translations.journal.hint,
                    style: TextStyle(color: context.palette.muted),
                  ),
                  for (final useRemote in [false, true]) ...[
                    const SizedBox(height: LatteSpace.lg),
                    _Version(
                      name: useRemote ? 'PRONOTE' : translations.common.appName,
                      values: useRemote ? conflict.remote : conflict.local,
                    ),
                    const SizedBox(height: LatteSpace.sm),
                    FButton(
                      variant: useRemote ? FButtonVariant.outline : FButtonVariant.primary,
                      onPress: w.syncing
                          ? null
                          : () async {
                              try {
                                await w.resolveJournal(
                                  conflict,
                                  useRemote: useRemote,
                                );
                              } catch (e) {
                                if (context.mounted) {
                                  feedback(context, message(e));
                                }
                              }
                            },
                      child: Flexible(
                        child: Text(useRemote ? translations.journal.keepPronote : translations.journal.keepCafeLatte, textAlign: .center),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Version extends StatelessWidget {
  const _Version({required this.name, required this.values});
  final String name;
  final Json values;
  @override
  Widget build(BuildContext context) => VersionPanel(
    title: name,
    children: [
      for (final (key, label) in [
        ('content', translations.common.lesson),
        ('homework', translations.common.homework),
      ])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: LatteSpace.xs),
          child: Text(
            translations.journal.valueLine(label: label, value: (values[key] as String? ?? '').isEmpty ? translations.common.notProvided : values[key] as String),
          ),
        ),
    ],
  );
}
