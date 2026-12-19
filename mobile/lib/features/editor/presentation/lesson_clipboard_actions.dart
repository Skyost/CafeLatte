import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/latte_sheet.dart';
import 'package:cafe_latte/features/editor/domain/event_content.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Groups local actions separately from PRONOTE sends in the agenda and editor.
List<Widget> lessonClipboardGroups({
  required bool canPaste,
  required bool canSend,
  required ValueChanged<LessonClipboardAction> onSelect,
  bool includeCopy = false,
}) {
  /// Keeps the same clipboard availability check for every paste variant.
  FTile tile(String title, IconData icon, LessonClipboardAction action) {
    final bool enabled = canPaste || action == LessonClipboardAction.copy;
    return FTile(
      prefix: Icon(icon),
      title: Text(title, softWrap: true, maxLines: 5, overflow: TextOverflow.visible),
      enabled: enabled,
      onPress: enabled ? () => onSelect(action) : null,
    );
  }

  return [
    if (canSend) ServiceHeading(text: translations.editor.localPaste, first: true),
    FTileGroup(
      children: [
        if (includeCopy) tile(translations.editor.copyAction, FLucideIcons.clipboardCopy, .copy),
        tile(includeCopy ? translations.editor.pasteAction : translations.editor.pasteAppend, FLucideIcons.clipboardPaste, .append),
        tile(translations.editor.pasteReplace, FLucideIcons.replace, .replace),
      ],
    ),
    if (canSend) ...[
      ServiceHeading(text: translations.editor.sendPaste, first: true),
      FTileGroup(
        children: [
          tile(translations.editor.pasteAndSend, FLucideIcons.send, .appendAndSend),
          tile(translations.editor.pasteReplaceAndSend, FLucideIcons.send, .replaceAndSend),
        ],
      ),
    ],
  ];
}

/// Full-width actions keep the publication verb readable on small phones.
Future<LessonClipboardAction?> showPasteOptions(BuildContext context, {required String? source, required bool canSend}) => showFSheet<LessonClipboardAction>(
  context: context,
  side: .btt,
  mainAxisMaxRatio: .9,
  builder: (context) => LatteActionSheet(
    title: translations.editor.pasteAction,
    icon: FLucideIcons.clipboardPaste,
    children: [
      if (source case final String title when title.isNotEmpty)
        Text(
          translations.editor.pasteFrom(source: title),
          style: TextStyle(color: context.palette.muted),
        ),
      ...lessonClipboardGroups(canPaste: true, canSend: canSend, onSelect: (action) => Navigator.pop(context, action)),
    ],
  ),
);
