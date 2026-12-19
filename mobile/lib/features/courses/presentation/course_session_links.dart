import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/courses/presentation/lesson_picker.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

/// Manage the individual agenda occurrences using a reusable lesson plan.
class CourseSessionLinks extends ConsumerWidget {
  /// Open associations for an existing library record.
  const CourseSessionLinks({super.key, required this.courseId});

  /// Notebook identifier shared by all occurrences of this course.
  final String courseId;

  /// Links [row] to this plan, or unlinks it.
  void toggle(BuildContext context, Workspace workspace, Entry row) {
    final Map<String, dynamic> data = {...row.data};
    if (data['courseId'] == courseId) {
      data.remove('courseId');
    } else {
      data['courseId'] = courseId;
    }
    try {
      workspace.save(row.id, data, before: row);
    } catch (issue) {
      feedback(context, message(issue));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Workspace workspace = ref.watch(workspaceProvider);
    return SubPage(
      title: translations.courses.sessionLinks,
      children: [
        Text(translations.courses.linkHint, style: TextStyle(color: context.palette.muted)),
        const SizedBox(height: LatteSpace.lg),
        LessonPicker(
          lessons: workspace.entries.where((e) => !e.deleted && e.kind == 'lesson' && e.start != null),
          empty: translations.courses.emptyLessons,
          first: (lesson) => lesson.data['courseId'] == courseId,
          tile: (row, details) {
            final bool linked = row.data['courseId'] == courseId;
            final bool other = !linked && row.data['courseId'] != null;
            return FTile(
              prefix: Icon(linked ? FLucideIcons.squareCheck : FLucideIcons.square),
              title: Text(row.lessonHeading, maxLines: 3, overflow: TextOverflow.ellipsis),
              subtitle: Text([details, if (other) translations.courses.otherCourse].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
              onPress: other ? null : () => toggle(context, workspace, row),
            );
          },
        ),
      ],
    );
  }
}
