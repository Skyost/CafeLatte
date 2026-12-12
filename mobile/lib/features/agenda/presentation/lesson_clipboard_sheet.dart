import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/editor/data/event_clipboard.dart';
import 'package:cafe_latte/features/editor/domain/event_content.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Offers the journal actions for a long-pressed lesson, following the current clipboard.
Future<LessonClipboardAction?> showLessonClipboard(BuildContext context, Entry entry, EventClipboard clipboard) => showFSheet<LessonClipboardAction>(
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
              mainAxisSize: MainAxisSize.min,
              children: [
                Text([entry.timetableTitle, if (entry.data['group'] case final String group when group.isNotEmpty) group].join(' · '), style: display.copyWith(fontSize: LatteTextSize.title)),
                const SizedBox(height: LatteSpace.md),
                FTileGroup(
                  children: [
                    FTile(prefix: const Icon(FLucideIcons.clipboardCopy), title: Text(translations.editor.copyAction), onPress: () => Navigator.pop(context, LessonClipboardAction.copy)),
                    FTile(
                      prefix: const Icon(FLucideIcons.clipboardPaste),
                      title: Text(translations.editor.pasteAction),
                      enabled: paste,
                      onPress: paste ? () => Navigator.pop(context, LessonClipboardAction.append) : null,
                    ),
                    FTile(
                      prefix: const Icon(FLucideIcons.replace),
                      title: Text(translations.editor.pasteReplace),
                      enabled: paste,
                      onPress: paste ? () => Navigator.pop(context, LessonClipboardAction.replace) : null,
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ),
  ),
);
