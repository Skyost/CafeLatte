import 'dart:typed_data';

import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/notebook_tab_body.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/progress_dialog.dart';
import 'package:cafe_latte/design/widgets/search_result_message.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/backup/data/notebook_archive.dart';
import 'package:cafe_latte/features/courses/domain/course_library.dart';
import 'package:cafe_latte/features/courses/domain/course_pdf.dart';
import 'package:cafe_latte/features/courses/presentation/course_classification.dart';
import 'package:cafe_latte/features/courses/presentation/course_select.dart';
import 'package:cafe_latte/features/editor/presentation/entry_editor.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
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
    final List<Entry> courses = selection.where((e) => e.kind == 'course').toList();
    final bool hasCourses = all.any((e) => e.kind == 'course');
    final bool showFilters = hasCourses || levels.isNotEmpty;
    final String title = current?.title ?? translations.courses.all;
    final Map<String, String> names = {for (final e in all) e.id: e.title};
    return NotebookTabBody(
      addLabel: translations.courses.newCourse,
      onAdd: edit,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(0, LatteSpace.xs, 0, 96),
        children: [
          if (!hasCourses) ...[
            EmptyPanel(icon: FLucideIcons.bookOpen, title: translations.courses.emptyLibrary, text: translations.courses.emptyHint),
            const SizedBox(height: LatteSpace.lg),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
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
                child: Text(translations.courses.fromAgenda),
              ),
              FButton(
                variant: FButtonVariant.outline,
                mainAxisSize: MainAxisSize.min,
                onPress: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CourseClassification())),
                prefix: const Icon(FLucideIcons.listTree),
                child: Text(translations.courses.organization),
              ),
              if (!showFilters)
                FButton(
                  variant: .outline,
                  mainAxisSize: .min,
                  onPress: busy ? null : () => transfer('import', selection, title),
                  prefix: const Icon(FLucideIcons.upload),
                  child: Text(translations.courses.importArchive),
                ),
            ],
          ),
          if (showFilters) ...[
            const SizedBox(height: LatteSpace.lg),
            PaperPanel(
              child: Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CourseSelect(
                    label: translations.courses.level,
                    empty: translations.courses.all,
                    rows: levels,
                    value: current?.id ?? '',
                    onChanged: (v) => setState(() {
                      level = v;
                      limit = 40;
                    }),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (final (ext, icon, label) in [
                        ('pdf', FLucideIcons.fileText, translations.courses.pdf),
                        ('json', FLucideIcons.archive, translations.courses.archive),
                        ('import', FLucideIcons.upload, translations.courses.importArchive),
                      ])
                        IconAction(icon: icon, label: label, onPress: busy || ext != 'import' && courses.isEmpty ? null : () => transfer(ext, selection, title)),
                    ],
                  ),
                  if (hasCourses && courses.isEmpty)
                    Semantics(
                      container: true,
                      liveRegion: true,
                      child: Column(
                        crossAxisAlignment: .start,
                        spacing: 4,
                        children: [
                          Text(translations.courses.empty, style: context.theme.typography.body.sm.copyWith(fontWeight: .w600)),
                          Text(translations.courses.emptyHint, style: context.theme.typography.body.xs.copyWith(color: context.theme.colors.mutedForeground)),
                        ],
                      ),
                    ),
                  if (courses.isNotEmpty)
                    FTileGroup(
                      style: const .delta(decoration: .value(BoxDecoration())),
                      children: [
                        for (final row in courses.take(limit))
                          FTile(
                            onPress: () => edit(row),
                            title: Text(row.title),
                            subtitle: row.data['levelId'] == null && row.data['chapterId'] == null ? null : Text([?names[row.data['levelId']], ?names[row.data['chapterId']]].join(' · ')),
                            suffix: const Icon(FLucideIcons.chevronRight),
                          ),
                      ],
                    ),
                  if (courses.length > limit) FButton(variant: FButtonVariant.outline, onPress: () => setState(() => limit += 40), child: Text(translations.courses.more)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Explicit selection keeps timetable entries out of the library until requested.
class _AgendaImport extends ConsumerStatefulWidget {
  const _AgendaImport();
  @override
  ConsumerState<_AgendaImport> createState() => _AgendaImportState();
}

class _AgendaImportState extends ConsumerState<_AgendaImport> {
  String query = '';
  int limit = 30;
  @override
  Widget build(BuildContext context) {
    final Workspace w = ref.watch(workspaceProvider);
    final List<Entry> lessons =
        w.entries.where((e) => !e.deleted && e.kind == 'lesson' && [e.title, e.data['lessonTitle'], e.data['group'], e.data['start']].join(' ').toLowerCase().contains(query.toLowerCase())).toList()
          ..sort((a, b) => b.start!.compareTo(a.start!));
    final Set<String> ids = w.entries.where((e) => !e.deleted && e.kind == 'course').map((e) => e.id).toSet();
    return SubPage(
      title: translations.courses.chooseLesson,
      children: [
        FTextField(
          label: Text(translations.courses.searchLessons),
          control: FTextFieldControl.managed(
            onChange: (v) => setState(() {
              query = v.text;
              limit = 30;
            }),
          ),
        ),
        const SizedBox(height: LatteSpace.md),
        if (lessons.isEmpty) SearchResultMessage(translations.courses.emptyLessons),
        if (lessons.isNotEmpty)
          FTileGroup(
            children: [
              for (final row in lessons.take(limit))
                FTile(
                  title: Text(agendaLessonTitle(row)),
                  subtitle: Text(
                    [DateFormat.yMMMd('fr').add_Hm().format(row.start!), row.data['group'], if (ids.contains(row.data['courseId'])) translations.courses.linked].whereType<String>().join(' · '),
                  ),
                  suffix: Icon(ids.contains(row.data['courseId']) ? FLucideIcons.check : FLucideIcons.plus),
                  onPress: ids.contains(row.data['courseId'])
                      ? null
                      : () async {
                          try {
                            final Entry course = await runWithProgress(context, label: translations.courses.importing, task: () => importCourse(w, row));
                            if (context.mounted) {
                              Navigator.pop(context, course);
                            }
                          } catch (e) {
                            if (context.mounted) {
                              feedback(context, message(e));
                            }
                          }
                        },
                ),
            ],
          ),
        if (lessons.length > limit) FButton(variant: FButtonVariant.outline, onPress: () => setState(() => limit += 30), child: Text(translations.courses.more)),
      ],
    );
  }
}
