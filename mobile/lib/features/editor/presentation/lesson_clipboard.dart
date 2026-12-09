part of 'entry_editor.dart';

/// Copies a saved lesson from the timetable, using the same snapshot as its editor.
Future<String> copyStoredLesson(Workspace workspace, Entry entry) async {
  final Session? session = workspace.session;
  final draft = _LessonJournalDraft(old: entry.data);
  try {
    final EventContent snapshot = await draft.snapshot(entry.title, workspace, entry.id);
    if (workspace.session != session) {
      return translations.common.notebookChanged;
    }
    return await _copyEventContent(workspace, snapshot);
  } finally {
    draft.dispose();
  }
}

/// Writes the notebook snapshot and reports whether any documents stayed with the original lesson.
Future<String> _copyEventContent(Workspace workspace, EventContent content) async {
  if (content.notes.isEmpty) {
    workspace.eventClipboard.clear();
    return content.omitted ? translations.editor.onlyPronoteDocuments : translations.editor.emptyCopy;
  }
  try {
    await workspace.eventClipboard.copy(content);
    if (workspace.eventClipboard.value == content) {
      final String notice = content.omitted ? translations.editor.contentCopiedWithoutDocuments : translations.editor.contentCopied;
      return content.mixedTypes ? '$notice ${translations.editor.combinedTypesOmitted}' : notice;
    }
  } on PlatformException {
    return translations.editor.copyFailed;
  }
  return translations.editor.copyFailed;
}
