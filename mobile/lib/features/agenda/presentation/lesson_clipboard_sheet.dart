import 'package:cafe_latte/design/widgets/latte_sheet.dart';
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
  builder: (context) => ValueListenableBuilder<EventContent?>(
    valueListenable: clipboard,
    builder: (context, copy, _) => LatteActionSheet(
      title: [entry.timetableTitle, if (entry.data['group'] case final String group when group.isNotEmpty) group].join(' · '),
      children: lessonClipboardGroups(
        includeCopy: true,
        canPaste: copy != null && !journalIsReadOnly(entry.data['journalAccess']),
        canSend: connected && canSendJournal(entry.data),
        onSelect: (action) => Navigator.pop(context, action),
      ),
    ),
  ),
);
