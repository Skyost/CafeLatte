import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/editor/data/event_clipboard.dart';
import 'package:cafe_latte/features/editor/domain/event_content.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_clipboard_actions.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Offers the journal actions for a long-pressed lesson, following the current clipboard.
Future<LessonClipboardAction?> showLessonClipboard(BuildContext context, Entry entry, EventClipboard clipboard, {required bool connected}) => showFSheet<LessonClipboardAction>(
  context: context,
  side: FLayout.btt,
  mainAxisMaxRatio: .9,
  builder: (context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.palette.page,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(LatteRadius.xl)),
    ),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(LatteSpace.lg),
        child: ValueListenableBuilder<EventContent?>(
          valueListenable: clipboard,
          builder: (context, copy, _) {
            final bool paste = copy != null && !journalIsReadOnly(entry.data['journalAccess']);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: LatteSpace.md,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text([entry.timetableTitle, if (entry.data['group'] case final String group when group.isNotEmpty) group].join(' · '), style: display.copyWith(fontSize: LatteTextSize.title)),
                ...lessonClipboardGroups(
                  includeCopy: true,
                  canPaste: paste,
                  canSend: connected && canSendJournal(entry.data),
                  onSelect: (action) => Navigator.pop(context, action),
                ),
              ],
            );
          },
        ),
      ),
    ),
  ),
);
