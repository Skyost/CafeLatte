import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/search_result_message.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/courses/domain/course_library.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';

/// Manage the individual agenda occurrences using a reusable lesson plan.
class CourseSessionLinks extends ConsumerStatefulWidget {
  /// Open associations for an existing library record.
  const CourseSessionLinks({super.key, required this.courseId});

  /// Notebook identifier shared by all occurrences of this course.
  final String courseId;
  @override
  ConsumerState<CourseSessionLinks> createState() => _SessionLinksState();
}

class _SessionLinksState extends ConsumerState<CourseSessionLinks> {
  String query = '';
  int limit = 20;

  @override
  Widget build(BuildContext context) {
    final Workspace workspace = ref.watch(workspaceProvider);
    final List<Entry> choices =
        workspace.entries
            .where(
              (e) => !e.deleted && e.kind == 'lesson' && e.start != null && [e.title, e.data['lessonTitle'], e.data['group'], e.data['start']].join(' ').toLowerCase().contains(query.toLowerCase()),
            )
            .toList()
          ..sort((a, b) {
            final bool left = a.data['courseId'] == widget.courseId;
            final bool right = b.data['courseId'] == widget.courseId;
            return left == right
                ? b.start!.compareTo(a.start!)
                : left
                ? -1
                : 1;
          });
    return SubPage(
      title: translations.courses.sessionLinks,
      children: [
        Text(translations.courses.linkHint),
        const SizedBox(height: LatteSpace.md),
        FTextField(
          label: Text(translations.courses.searchLessons),
          control: FTextFieldControl.managed(
            onChange: (value) => setState(() {
              query = value.text;
              limit = 20;
            }),
          ),
        ),
        const SizedBox(height: LatteSpace.md),
        if (choices.isEmpty) SearchResultMessage(translations.courses.emptyLessons),
        if (choices.isNotEmpty)
          FTileGroup(
            children: [
              for (final row in choices.take(limit))
                FTile(
                  title: Text(agendaLessonTitle(row)),
                  subtitle: Text(
                    [
                      DateFormat.yMMMd('fr').add_Hm().format(row.start!),
                      row.data['group'],
                      if (row.data['courseId'] != null && row.data['courseId'] != widget.courseId) translations.courses.otherCourse,
                    ].whereType<String>().join(' · '),
                  ),
                  prefix: Icon(row.data['courseId'] == widget.courseId ? FLucideIcons.squareCheck : FLucideIcons.square),
                  onPress: row.data['courseId'] != null && row.data['courseId'] != widget.courseId
                      ? null
                      : () {
                          final Map<String, dynamic> data = {...row.data};
                          if (data['courseId'] == widget.courseId) {
                            data.remove('courseId');
                          } else {
                            data['courseId'] = widget.courseId;
                          }
                          try {
                            workspace.save(row.id, data, before: row);
                          } catch (issue) {
                            feedback(context, message(issue));
                          }
                        },
                ),
            ],
          ),
        if (choices.length > limit) FButton(variant: FButtonVariant.outline, onPress: () => setState(() => limit += 20), child: Text(translations.courses.more)),
      ],
    );
  }
}
