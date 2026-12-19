import 'dart:typed_data';

import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/command_menu.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/notebook_tab_body.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/progress_dialog.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/backup/data/notebook_archive.dart';
import 'package:cafe_latte/features/courses/domain/course_library.dart';
import 'package:cafe_latte/features/courses/domain/course_pdf.dart';
import 'package:cafe_latte/features/courses/presentation/course_classification.dart';
import 'package:cafe_latte/features/courses/presentation/course_select.dart';
import 'package:cafe_latte/features/courses/presentation/lesson_picker.dart';
import 'package:cafe_latte/features/editor/presentation/entry_editor.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/notebook/presentation/notebook_split.dart';
import 'package:cafe_latte/features/search/domain/notebook_search.dart' show fold;
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:collection/collection.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Library of deliberately saved lesson plans, independent of their scheduled uses.
class CourseLibraryView extends ConsumerStatefulWidget {
  /// Opens the library in the current notebook.
  const CourseLibraryView({super.key});
  @override
  ConsumerState<CourseLibraryView> createState() => _CourseLibraryState();
}

class _CourseLibraryState extends ConsumerState<CourseLibraryView> {
  String level = '';

  /// Previewed course in the current landscape view.
  String? selectedId;
  bool busy = false;
  int limit = 40;
  Future<void> edit([Entry? row]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => EntryEditor(initialKind: 'course', entry: row, day: clock.now(), template: row == null && level.isNotEmpty ? {'levelId': level} : null),
    ),
  );
  Future<void> transfer(String extension, List<Entry> selection, String title) async {
    final Workspace w = ref.read(workspaceProvider);
    final Session owner = w.session!;
    setState(() => busy = true);
    try {
      if (extension == 'import') {
        final List<PlatformFile> files = await FilePicker.pickFiles();
        if (files.isEmpty) {
          return;
        }
        final NotebookArchive archive = NotebookArchive.read(await files.first.xFile.readAsBytes());
        if (archive.items.any((r) => !libraryKinds.contains(r['data']['kind']))) {
          throw FormatException(translations.courses.onlyLibrary);
        }
        if (!mounted) {
          return;
        }
        final int count = w.restoreNotebook(archive, owner);
        feedback(context, translations.courses.imported(count: count));
      } else {
        final Uint8List bytes = await runWithProgress(
          context,
          label: translations.backup.preparingBackup,
          task: () => extension == 'pdf' ? coursePdf(title, selection.where((e) => e.kind == 'course').toList(), w.entries) : w.exportNotebook(selection),
        );
        if (!mounted || w.session != owner) {
          return;
        }
        await FilePicker.saveFile(
          fileName: 'Cafe Latte - ${title.replaceAll(RegExp(r'[^\wÀ-ÿ -]'), '_')}.$extension',
          bytes: bytes,
          mimeType: extension == 'pdf' ? 'application/pdf' : 'application/json',
        );
      }
    } catch (e) {
      if (mounted) {
        feedback(context, message(e));
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Workspace w = ref.watch(workspaceProvider);
    final List<Entry> all = w.entries.where((e) => !e.deleted).toList();
    final List<Entry> levels = all.where((e) => e.kind == 'courseLevel').toList();
    final Entry? current = levels.where((e) => e.id == level).firstOrNull;
    final List<Entry> selection = libraryRows(all, current?.id ?? '');
    // Reading order: by level when all are shown, then by chapter, with unclassified plans last.
    final Map<String, String> names = {for (final e in all) e.id: e.title};
    String heading(Entry course) => names[course.data[current == null ? 'levelId' : 'chapterId']] ?? '';
    final List<Entry> courses = selection.where((e) => e.kind == 'course').toList();
    mergeSort(courses, compare: (a, b) => _unclassifiedLast(names[a.data['chapterId']] ?? '', names[b.data['chapterId']] ?? ''));
    mergeSort(courses, compare: (a, b) => _unclassifiedLast(heading(a), heading(b)));
    final bool hasCourses = all.any((e) => e.kind == 'course');
    final String title = current?.title ?? translations.courses.all;
    final Entry? selected = !NotebookSplit.fits(context) ? null : courses.take(limit).where((entry) => entry.id == selectedId).firstOrNull ?? courses.firstOrNull;
    final Map<String, List<Entry>> groups = courses.take(limit).groupListsBy(heading);
    final Widget list = ListView(
      padding: const EdgeInsets.fromLTRB(0, LatteSpace.xs, 0, 96),
      children: [
        if (!hasCourses) ...[
          EmptyPanel(icon: FLucideIcons.bookOpen, title: translations.courses.emptyLibrary, text: translations.courses.emptyHint),
          const SizedBox(height: LatteSpace.lg),
        ],
        Wrap(
          spacing: LatteSpace.sm,
          runSpacing: LatteSpace.sm,
          children: [
            FButton(
              variant: FButtonVariant.outline,
              mainAxisSize: MainAxisSize.min,
              onPress: () async {
                final Entry? row = await Navigator.push<Entry>(context, MaterialPageRoute(builder: (_) => const _AgendaImport()));
                if (row != null && mounted) {
                  await edit(row);
                }
              },
              prefix: const Icon(FLucideIcons.calendarPlus),
              child: Flexible(child: Text(translations.courses.fromAgenda, textAlign: TextAlign.center)),
            ),
            FButton(
              variant: FButtonVariant.outline,
              mainAxisSize: MainAxisSize.min,
              onPress: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CourseClassification())),
              prefix: const Icon(FLucideIcons.listTree),
              child: Flexible(child: Text(translations.courses.organization, textAlign: TextAlign.center)),
            ),
            if (!hasCourses)
              FButton(
                variant: .outline,
                mainAxisSize: .min,
                onPress: busy ? null : () => transfer('import', selection, title),
                prefix: const Icon(FLucideIcons.upload),
                child: Flexible(child: Text(translations.courses.importArchive, textAlign: TextAlign.center)),
              ),
          ],
        ),
        if (hasCourses) ...[
          const SizedBox(height: LatteSpace.lg),
          Row(
            crossAxisAlignment: .end,
            spacing: LatteSpace.sm,
            children: [
              Expanded(
                child: levels.isEmpty
                    ? const SizedBox.shrink()
                    : CourseSelect(
                        label: translations.courses.level,
                        empty: translations.courses.all,
                        rows: levels,
                        value: current?.id ?? '',
                        onChanged: (v) => setState(() {
                          level = v;
                          limit = 40;
                        }),
                      ),
              ),
              CommandMenu(
                label: translations.courses.listOptions,
                commands: [
                  for (final (extension, icon, label) in [
                    ('pdf', FLucideIcons.fileText, translations.courses.pdf),
                    ('json', FLucideIcons.archive, translations.courses.archive),
                    ('import', FLucideIcons.upload, translations.courses.importArchive),
                  ])
                    (icon: icon, label: label, onPress: busy || extension != 'import' && courses.isEmpty ? null : () => transfer(extension, selection, title)),
                ],
              ),
            ],
          ),
          if (courses.isEmpty) ...[
            const SizedBox(height: LatteSpace.lg),
            Semantics(
              container: true,
              liveRegion: true,
              child: EmptyPanel(icon: FLucideIcons.bookOpen, title: translations.courses.empty, text: translations.courses.emptyHint),
            ),
          ],
          for (final MapEntry(key: name, value: rows) in groups.entries) ...[
            // A single unnamed group needs no heading.
            if (groups.length > 1 || name.isNotEmpty)
              ServiceHeading(text: name.isNotEmpty ? name : (current == null ? translations.courses.unclassified : translations.courses.noChapter))
            else
              const SizedBox(height: LatteSpace.lg),
            FTileGroup(
              children: [
                for (final row in rows)
                  FTile(
                    selected: selected?.id == row.id,
                    onPress: selected == null ? () => edit(row) : () => setState(() => selectedId = row.id),
                    prefix: Icon(FLucideIcons.bookOpen, color: context.palette.roast),
                    title: Text(row.title, maxLines: 3, softWrap: true, overflow: TextOverflow.ellipsis),
                    subtitle: current == null && names[row.data['chapterId']] != null ? Text(names[row.data['chapterId']]!) : null,
                    suffix: const Icon(FLucideIcons.chevronRight),
                  ),
              ],
            ),
          ],
          if (courses.length > limit) ...[
            const SizedBox(height: LatteSpace.lg),
            FButton(
              variant: FButtonVariant.outline,
              onPress: () => setState(() => limit += 40),
              child: Flexible(child: Text(translations.courses.more, textAlign: .center)),
            ),
          ],
        ],
      ],
    );
    final Widget library = NotebookTabBody(
      addLabel: translations.courses.newCourse,
      onAdd: edit,
      child: list,
    );
    return selected == null ? library : NotebookSplit(list: library, entry: selected, onEdit: () => edit(selected));
  }
}

/// Alphabetical order that leaves the plans without a level or chapter at the end.
int _unclassifiedLast(String a, String b) => a.isEmpty == b.isEmpty ? fold(a).compareTo(fold(b)) : (a.isEmpty ? 1 : -1);

/// Explicit selection keeps timetable entries out of the library until requested.
class _AgendaImport extends ConsumerWidget {
  /// Returns the created or already linked plan to the library.
  const _AgendaImport();

  /// Copies [lesson] and its documents, then closes the page.
  Future<void> import(BuildContext context, Workspace workspace, Entry lesson) async {
    try {
      final Entry course = await runWithProgress(context, label: translations.courses.importing, task: () => importCourse(workspace, lesson));
      if (context.mounted) {
        Navigator.pop(context, course);
      }
    } catch (e) {
      if (context.mounted) {
        feedback(context, message(e));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Workspace w = ref.watch(workspaceProvider);
    final Set<String> ids = w.entries.where((e) => !e.deleted && e.kind == 'course').map((e) => e.id).toSet();
    return SubPage(
      title: translations.courses.chooseLesson,
      children: [
        LessonPicker(
          lessons: w.entries.where((e) => !e.deleted && e.start != null && hasReusableContent(e.data)),
          empty: translations.courses.noLessonWithContent,
          tile: (row, details) {
            final bool linked = ids.contains(row.data['courseId']);
            return FTile(
              title: Text(row.lessonHeading, maxLines: 3, overflow: TextOverflow.ellipsis),
              subtitle: Text([details, if (linked) translations.courses.linked].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
              suffix: Icon(linked ? FLucideIcons.check : FLucideIcons.plus),
              onPress: linked ? null : () => import(context, w, row),
            );
          },
        ),
      ],
    );
  }
}
