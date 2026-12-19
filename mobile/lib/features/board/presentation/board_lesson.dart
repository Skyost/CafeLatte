import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/board/domain/board_lesson_provider.dart';
import 'package:cafe_latte/features/editor/domain/due_date.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_text.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_parts.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';

/// The current or next lesson, without reminders or private preparation notes.
class BoardLesson extends ConsumerWidget {
  /// Watches the notebook independently of the projection's clock ticks.
  const BoardLesson({super.key});

  /// Board cards keep their light surface even when the notebook uses its evening palette.
  static final FThemeData _theme = LattePalette.light.theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final BoardLessonSelection? lesson = ref.watch(boardLessonProvider);
    final Color label = LattePalette.light.crema;
    if (lesson == null) {
      return Text(
        translations.board.noLesson,
        textAlign: TextAlign.center,
        style: TextStyle(color: label),
      );
    }
    final Entry entry = lesson.entry;
    final Json data = entry.data;
    final String title = (data['lessonTitle'] as String? ?? '').trim();
    final DateTime? end = DateTime.tryParse(data['end'] as String? ?? '')?.toLocal();
    final DateFormat time = DateFormat('HH:mm', 'fr_FR');
    final String when = [
      if (lesson.current) translations.board.lessonNow else translations.board.lessonNext,
      [time.format(entry.start!), if (end != null) time.format(end)].join(' – '),
      if (data['group'] case final String group when group.isNotEmpty) group,
    ].join(' · ');
    final List<Assignment> expected = lesson.expected.where(_hasWork).toList();
    final List<Assignment> given = courseAssignments(data).where(_hasWork).toList();
    return FTheme(
      key: ValueKey(entry.id),
      data: _theme,
      child: Column(
        spacing: LatteSpace.xs,
        children: [
          Text(
            when,
            textAlign: TextAlign.center,
            style: TextStyle(color: label),
          ),
          Text(
            title.isEmpty ? entry.timetableTitle : title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: LatteTextSize.headline, height: 1.15, fontWeight: LatteWeight.bold, color: LattePalette.light.ink),
          ),
          if (title.isNotEmpty) Text(entry.timetableTitle, style: TextStyle(color: label)),
          if (data['content'] case final String content when content.trim().isNotEmpty) LessonText(centered: true, text: content, ops: data['contentOps'] as List?),
          for (final Json block in (data['additionalContents'] as List? ?? []).whereType<Json>()) ...[
            if (block['title'] case final String heading when heading.trim().isNotEmpty)
              Text(
                heading,
                textAlign: TextAlign.center,
                style: TextStyle(color: LattePalette.light.ink, fontWeight: LatteWeight.bold),
              ),
            if (block['ops'] case final List<dynamic> ops) LessonText(centered: true, text: ops.whereType<Json>().map((op) => op['insert']).join().replaceFirst(RegExp(r'\n$'), ''), ops: ops),
          ],
          if (expected.isNotEmpty || given.isNotEmpty)
            Container(
              margin: const EdgeInsets.symmetric(vertical: LatteSpace.xs),
              padding: const EdgeInsets.symmetric(horizontal: LatteSpace.md),
              decoration: BoxDecoration(color: LattePalette.light.page.withValues(alpha: .7), borderRadius: BorderRadius.circular(LatteRadius.md)),
              child: FAccordion(
                children: [
                  if (expected.isNotEmpty) _work(translations.board.lessonExpected, FLucideIcons.clipboardCheck, expected, showDue: false, divider: given.isNotEmpty),
                  if (given.isNotEmpty) _work(translations.common.homework, FLucideIcons.clipboardList, given, showDue: true),
                ],
              ),
            ),
          FButton(
            variant: FButtonVariant.outline,
            size: FButtonSizeVariant.sm,
            mainAxisSize: MainAxisSize.min,
            prefix: const Icon(FLucideIcons.folderOpen),
            onPress: () => Navigator.pop(context, entry),
            child: Text(translations.common.open),
          ),
        ],
      ),
    );
  }

  /// A file can be the only instruction.
  static bool _hasWork(Assignment task) => task.text.trim().isNotEmpty || task.attachments.isNotEmpty;

  /// Both sections open independently. Only new work needs a deadline.
  static FAccordionItem _work(String label, IconData icon, List<Assignment> tasks, {required bool showDue, bool divider = false}) {
    final TextStyle caption = TextStyle(fontFamily: sans, color: LattePalette.light.crema, fontWeight: LatteWeight.semibold);
    return FAccordionItem(
      key: ValueKey(label),
      dividerBuilder: (context, style) => divider ? FAccordionItem.defaultDividerBuilder(context, style) : const SizedBox.shrink(),
      title: Row(
        spacing: LatteSpace.sm,
        children: [
          Icon(icon, size: 18, color: caption.color),
          Expanded(child: Text(label, style: caption)),
          Container(
            margin: const EdgeInsets.only(right: LatteSpace.sm),
            padding: const EdgeInsets.symmetric(horizontal: LatteSpace.sm, vertical: 2),
            decoration: BoxDecoration(color: LattePalette.light.crema.withValues(alpha: .08), borderRadius: BorderRadius.circular(LatteRadius.sm)),
            child: Text('${tasks.length}', style: caption.copyWith(fontSize: LatteTextSize.md)),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: LatteSpace.sm,
        children: [
          for (final task in tasks)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (task.due case final String due when showDue && due.trim().isNotEmpty) Text(translations.editor.dueOn(due: dueLabel(due)), style: caption),
                if (task.text.trim().isNotEmpty) Text(task.text.trim(), style: TextStyle(color: LattePalette.light.ink)),
                for (final file in task.attachments)
                  Row(
                    spacing: LatteSpace.xs,
                    children: [
                      Icon(FLucideIcons.paperclip, size: 14, color: caption.color),
                      Expanded(child: Text(file.label, style: caption)),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
