import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/journal/domain/journal_status.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Link to the lessons whose PRONOTE version differs, shown on the account page.
class JournalConflictLink extends ConsumerWidget {
  /// Creates the link.
  const JournalConflictLink({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int count = ref.watch(journalStatusProvider.select((j) => j.conflicts.length));
    return FButton(
      variant: FButtonVariant.ghost,
      size: FButtonSizeVariant.sm,
      mainAxisSize: MainAxisSize.min,
      prefix: const Icon(FLucideIcons.gitCompareArrows),
      onPress: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const _JournalConflicts()),
      ),
      child: Text(
        count == 1 ? translations.journal.compareOne : translations.journal.compareMany(count: count),
      ),
    );
  }
}

class _JournalConflicts extends ConsumerWidget {
  const _JournalConflicts();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Workspace w = ref.watch(workspaceProvider);
    final JournalStatus journal = ref.watch(journalStatusProvider);
    return SubPage(
      title: translations.journal.title,
      children: [
        if (journal.notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: FAlert(
              icon: const Icon(FLucideIcons.info),
              title: Text(journal.notice!),
            ),
          ),
        if (journal.conflicts.isEmpty) PaperPanel(child: Text(translations.journal.upToDate)),
        for (final conflict in journal.conflicts)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: PaperPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CardTitle(
                    text: w.store.get(w.session!.scope, conflict.itemId)?.title ?? translations.common.lesson,
                    icon: FLucideIcons.bookOpen,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    translations.journal.hint,
                    style: TextStyle(color: context.palette.muted),
                  ),
                  for (final useRemote in [false, true]) ...[
                    const SizedBox(height: 14),
                    _Version(
                      name: useRemote ? 'PRONOTE' : translations.common.appName,
                      values: useRemote ? conflict.remote : conflict.local,
                    ),
                    const SizedBox(height: 8),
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
                      child: Text(
                        useRemote ? translations.journal.keepPronote : translations.journal.keepCafeLatte,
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
  Widget build(BuildContext context) => PaperPanel(
    color: context.palette.paper,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: TextStyle(color: context.palette.espresso, fontWeight: FontWeight.w700),
        ),
        for (final (key, label) in [
          ('content', translations.common.lesson),
          ('homework', translations.common.homework),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              translations.journal.valueLine(label: label, value: (values[key] as String? ?? '').isEmpty ? translations.common.notProvided : values[key] as String),
            ),
          ),
      ],
    ),
  );
}
