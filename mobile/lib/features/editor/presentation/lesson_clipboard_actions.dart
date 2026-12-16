import 'package:cafe_latte/features/editor/domain/event_content.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Groups local actions separately from PRONOTE sends in the agenda and editor.
List<FTileGroup> lessonClipboardGroups({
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
      title: Text(title),
      enabled: enabled,
      onPress: enabled ? () => onSelect(action) : null,
    );
  }

  return [
    FTileGroup(
      children: [
        if (includeCopy) tile(translations.editor.copyAction, FLucideIcons.clipboardCopy, .copy),
        tile(includeCopy ? translations.editor.pasteAction : translations.editor.pasteAppend, FLucideIcons.clipboardPaste, .append),
        tile(translations.editor.pasteReplace, FLucideIcons.replace, .replace),
      ],
    ),
    if (canSend)
      FTileGroup(
        children: [
          tile(translations.editor.pasteAndSend, FLucideIcons.send, .appendAndSend),
          tile(translations.editor.pasteReplaceAndSend, FLucideIcons.send, .replaceAndSend),
        ],
      ),
  ];
}
