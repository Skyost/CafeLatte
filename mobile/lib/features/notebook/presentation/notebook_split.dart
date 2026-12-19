import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/features/editor/domain/due_date.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_document.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_text.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_parts.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';

/// On large screens, browse the local notebook alongside a read-only preview.
/// Editing still uses the normal route, with draft protection and any required school refresh.
class NotebookSplit extends ConsumerWidget {
  /// Displays [entry] from [list] and opens it for editing through [onEdit].
  const NotebookSplit({super.key, required this.list, required this.entry, required this.onEdit});

  /// Minimum space for two readable panes.
  static bool fits(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    return size.width >= 900 && size.width > size.height;
  }

  /// Agenda, memo or course library.
  final Widget list;

  /// Selected notebook entry.
  final Entry entry;

  /// Opens the full editor.
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Json data = entry.data;
    final List<Assignment> tasks = courseAssignments(data);
    final List<Json> todos = (data['todos'] as List? ?? []).whereType<Json>().toList();
    final DateTime? end = DateTime.tryParse(data['end'] as String? ?? '')?.toLocal();
    final String detail = [
      if (entry.start case final DateTime start) [DateFormat('EEE d MMM · HH:mm', 'fr_FR').format(start), if (end != null) DateFormat.Hm('fr_FR').format(end)].join(' – '),
      data['group'],
      data['location'],
      entry.timetableNotice,
    ].whereType<String>().where((text) => text.isNotEmpty).join(' · ');
    final Workspace workspace = ref.read(workspaceProvider);

    /// Reuse the same opener and offline file cache as the editor.
    Widget files(List<dynamic> attachments) => LessonFiles(
      rows: [for (final row in attachments.whereType<Json>()) LessonFile(row)],
      workspace: workspace,
      itemId: entry.id,
      readOnly: true,
      loadLibrary: null,
      onBusy: (_) {},
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: LatteSpace.lg,
      children: [
        Expanded(child: list),
        Expanded(
          child: ListView(
            key: ValueKey(entry.id),
            primary: false,
            padding: const EdgeInsets.only(top: LatteSpace.xs, bottom: LatteSpace.lg),
            children: [
              PaperPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: LatteSpace.sm,
                  children: [
                    CardTitle(text: entry.timetableTitle),
                    if (detail.isNotEmpty) Text(detail, style: TextStyle(color: context.palette.muted)),
                    FButton(
                      variant: .outline,
                      prefix: const Icon(FLucideIcons.pencil),
                      onPress: onEdit,
                      child: Flexible(child: Text(translations.agenda.edit)),
                    ),
                    if (todos.isNotEmpty) ...[
                      ServiceHeading(text: translations.editor.toPrepare),
                      for (final todo in todos)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: LatteSpace.sm,
                          children: [
                            Icon(
                              todo['done'] == true ? FLucideIcons.squareCheck : FLucideIcons.square,
                              size: 18,
                              semanticLabel: todo['done'] == true ? translations.common.done : translations.editor.toPrepare,
                            ),
                            Expanded(
                              child: Text(todo['text'] as String, style: TextStyle(decoration: todo['done'] == true ? TextDecoration.lineThrough : null)),
                            ),
                          ],
                        ),
                    ],
                    if (data['lessonTitle'] case final String heading when heading.trim().isNotEmpty && heading.trim() != entry.timetableTitle.trim()) ServiceHeading(text: heading),
                    if (data['content'] case final String content when content.isNotEmpty) LessonText(text: content, ops: data['contentOps'] as List?),
                    if (data['attachments'] case final List<dynamic> attachments when attachments.isNotEmpty) files(attachments),
                    for (final block in (data['additionalContents'] as List? ?? []).whereType<Json>()) ...[
                      if (block['title'] case final String heading when heading.isNotEmpty) ServiceHeading(text: heading),
                      if (block['ops'] case final List<dynamic> ops) LessonText(text: ops.whereType<Json>().map((op) => op['insert']).join().replaceFirst(RegExp(r'\n$'), ''), ops: ops),
                      if (block['attachments'] case final List<dynamic> attachments when attachments.isNotEmpty) files(attachments),
                    ],
                    if (tasks.isNotEmpty) ...[
                      ServiceHeading(text: translations.common.homework),
                      for (final task in tasks) ...[
                        if (task.due case final String due when due.isNotEmpty)
                          Text(
                            translations.editor.dueOn(due: dueLabel(due)),
                            style: TextStyle(color: context.palette.muted),
                          ),
                        if (task.text.isNotEmpty) Text(task.text),
                        if (task.attachments.isNotEmpty) files(task.attachments),
                      ],
                    ],
                    if (entry.kind == 'lesson' && !hasLessonContent(data) && tasks.isEmpty) Text(translations.editor.noLessonContent, style: TextStyle(color: context.palette.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
