import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/form_validation.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/courses/domain/course_library.dart';
import 'package:cafe_latte/features/courses/presentation/course_select.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_visibility.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:uuid/uuid.dart';

/// Creates or renames a level, or a chapter within [levelId]. Returns the saved ID.
Future<String?> _editClassification(BuildContext context, Workspace w, {String? levelId, Entry? row}) async {
  final Session? session = w.session;
  final GlobalKey<FormState> form = GlobalKey<FormState>();
  final String kind = levelId == null ? 'courseLevel' : 'courseChapter';
  String value = row?.title ?? '';
  // Popping the dialog must not reopen the keyboard on the previous lesson field.
  FocusManager.instance.primaryFocus?.unfocus();
  final String? name = await showFDialog<String>(
    context: context,
    builder: (context, style, animation) => LatteDialog(
      animation: animation,
      title: row != null
          ? translations.courses.rename
          : levelId == null
          ? translations.courses.newLevel
          : translations.courses.newChapter,
      body: Form(
        key: form,
        child: FTextFormField(
          autofocus: row == null,
          label: Text(translations.courses.name),
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          control: FTextFieldControl.managed(
            initial: TextEditingValue(text: value),
            onChange: (v) => value = v.text,
          ),
          validator: (input) {
            final String name = (input ?? '').trim();
            if (name.isEmpty) {
              return translations.common.nameRequired;
            }
            final bool duplicate = w.entries.any(
              (e) => !e.deleted && e.id != row?.id && e.kind == kind && (levelId == null || e.data['levelId'] == levelId) && e.title.toLowerCase() == name.toLowerCase(),
            );
            return duplicate ? translations.courses.duplicate : null;
          },
        ),
      ),
      confirm: translations.common.save,
      onConfirm: () {
        if (validateNotebookForm(form)) {
          Navigator.pop(context, value.trim());
        }
      },
    ),
  );
  if (name == null || !context.mounted || session == null || w.session != session) {
    return null;
  }
  try {
    final String id = row?.id ?? const Uuid().v4();
    w.save(id, {'kind': kind, 'title': name, 'levelId': ?levelId}, before: row);
    return id;
  } catch (e) {
    feedback(context, message(e));
    return null;
  }
}

/// Selects or creates a classification without leaving the lesson draft.
class CourseClassificationField extends ConsumerWidget {
  /// With [levelId], show the chapters for that level. Otherwise show levels.
  const CourseClassificationField({super.key, required this.entries, this.levelId, required this.value, required this.onChanged});

  /// Snapshot already loaded by the lesson form.
  final List<Entry> entries;

  /// Parent level of a chapter picker.
  final String? levelId;

  /// Current selection, or the empty string for an unclassified lesson.
  final String value;

  /// Updates the draft after selection or successful creation.
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool level = levelId == null;
    final List<Entry> rows = entries.where((e) => !e.deleted && (level ? e.kind == 'courseLevel' : e.kind == 'courseChapter' && e.data['levelId'] == levelId)).toList();
    final String action = level ? translations.courses.newLevel : translations.courses.newChapter;

    /// Selects the new classification without leaving the lesson editor.
    Future<void> create() async {
      final String? id = await _editClassification(context, ref.read(workspaceProvider), levelId: levelId);
      if (context.mounted && id != null) {
        onChanged(id);
      }
    }

    if (rows.isEmpty) {
      return FButton(
        variant: .outline,
        prefix: const Icon(FLucideIcons.plus),
        onPress: create,
        child: Flexible(child: Text(action)),
      );
    }
    return Row(
      crossAxisAlignment: .end,
      spacing: LatteSpace.sm,
      children: [
        Expanded(
          child: CourseSelect(
            label: level ? translations.courses.level : translations.courses.chapter,
            empty: level ? translations.courses.unclassified : translations.courses.noChapter,
            rows: rows,
            value: value,
            onChanged: onChanged,
          ),
        ),
        IconAction(icon: FLucideIcons.plus, label: action, onPress: create, variant: .outline),
      ],
    );
  }
}

/// Manage level names, their chapters and the level suggested for each school class.
class CourseClassification extends ConsumerStatefulWidget {
  /// Opens the classification settings for the current notebook.
  const CourseClassification({super.key});
  @override
  ConsumerState<CourseClassification> createState() => _ClassificationState();
}

class _ClassificationState extends ConsumerState<CourseClassification> {
  int tab = 0;
  String selected = '';
  Future<void> remove(Workspace w, Entry row) async {
    try {
      if (w.entries.any((e) => !e.deleted && (e.data['levelId'] == row.id || e.data['chapterId'] == row.id))) {
        throw FormatException(translations.courses.inUse);
      }
      if (await confirmAction(context, title: row.title, confirm: translations.courses.delete) && mounted) {
        w.save(row.id, row.data, before: row, deleted: true);
      }
    } catch (e) {
      if (mounted) {
        feedback(context, message(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Workspace w = ref.watch(workspaceProvider);
    final List<Entry> rows = w.entries.where((e) => !e.deleted).toList();
    final List<Entry> levels = rows.where((e) => e.kind == 'courseLevel').toList();
    final String level = levels.any((e) => e.id == selected) ? selected : levels.firstOrNull?.id ?? '';
    final Map<String, Json> classes = {
      for (final e in rows)
        if (e.kind == 'courseClass' || e.kind == 'lesson' && (e.data['group'] as String? ?? '').isNotEmpty) courseClassKey(e.data): e.data,
    };
    final List<Entry> names = tab == 0 ? levels : rows.where((e) => e.kind == 'courseChapter' && e.data['levelId'] == level).toList();
    return SubPage(
      title: translations.courses.organization,
      children: [
        Segmented<int>(
          label: translations.courses.organization,
          icons: const {0: FLucideIcons.layers, 1: FLucideIcons.bookOpen, 2: FLucideIcons.users},
          wrapLabels: true,
          values: {0: translations.courses.levels, 1: translations.courses.chapters, 2: translations.courses.classes},
          value: tab,
          onChanged: (v) => setState(() => tab = v),
        ),
        const SizedBox(height: LatteSpace.lg),
        if (tab == 2) ...[
          if (classes.isEmpty) Text(translations.courses.emptyClasses),
          for (final pair in classes.entries)
            Builder(
              builder: (context) {
                final Json data = pair.value;
                final String title = (data['kind'] == 'courseClass' ? data['title'] : data['group']) as String;
                final String school = visibilitySchool(data);
                final String id = notebookSourceId('course-class:${pair.key}');
                final Entry? old = w.store.get(w.session!.scope, id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: LatteSpace.md),
                  child: CourseSelect(
                    label: [title, if (school.isNotEmpty) Uri.tryParse(school)?.host ?? school].join(' · '),
                    empty: translations.courses.unclassified,
                    rows: levels,
                    value: (old?.deleted == false ? old?.data['levelId'] as String? : null) ?? '',
                    onChanged: (v) {
                      try {
                        if (v.isEmpty) {
                          if (old != null) {
                            w.save(id, old.data, before: old, deleted: true);
                          }
                        } else {
                          w.save(id, {'kind': 'courseClass', 'title': title, 'levelId': v, 'visibilitySchool': school}, before: old);
                        }
                      } catch (e) {
                        feedback(context, message(e));
                      }
                    },
                  ),
                );
              },
            ),
        ] else ...[
          if (tab == 1) ...[
            CourseSelect(label: translations.courses.level, empty: translations.courses.unclassified, rows: levels, value: level, onChanged: (v) => setState(() => selected = v)),
            const SizedBox(height: LatteSpace.md),
          ],
          if (names.isNotEmpty)
            FTileGroup(
              children: [
                for (final row in names)
                  FTile(
                    title: Text(row.title),
                    onPress: () => _editClassification(context, w, levelId: tab == 1 ? level : null, row: row),
                    prefix: const Icon(FLucideIcons.pencil),
                    suffix: DeleteAction(label: translations.courses.delete, onPress: () => remove(w, row)),
                  ),
              ],
            ),
          const SizedBox(height: LatteSpace.md),
          FButton(
            variant: FButtonVariant.outline,
            onPress: tab == 0 || level.isNotEmpty ? () => _editClassification(context, w, levelId: tab == 1 ? level : null) : null,
            prefix: const Icon(FLucideIcons.plus),
            child: Text(tab == 0 ? translations.courses.newLevel : translations.courses.newChapter),
          ),
        ],
      ],
    );
  }
}
