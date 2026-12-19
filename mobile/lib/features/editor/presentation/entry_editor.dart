import 'dart:convert';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/day_field.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/form_validation.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/latte_sheet.dart';
import 'package:cafe_latte/design/widgets/navigation_tile.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/courses/presentation/course_select.dart';
import 'package:cafe_latte/features/courses/presentation/course_session_links.dart';
import 'package:cafe_latte/features/editor/domain/due_date.dart';
import 'package:cafe_latte/features/editor/domain/event_content.dart';
import 'package:cafe_latte/features/editor/domain/lesson_draft_update.dart';
import 'package:cafe_latte/features/editor/domain/repeat.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_clipboard_actions.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_document.dart';
import 'package:cafe_latte/features/holidays/data/school_holidays.dart';
import 'package:cafe_latte/features/holidays/domain/school_holidays_providers.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_parts.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/school/data/document_library.dart';
import 'package:cafe_latte/features/school/presentation/journal_publication_page.dart';
import 'package:cafe_latte/features/school/presentation/teacher_reconnect.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:collection/collection.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

part 'entry_editor_sections.dart';
part 'entry_navigation.dart';
part 'entry_repeats.dart';
part 'lesson_clipboard.dart';
part 'refreshing_lesson_editor.dart';
part 'lesson_journal.dart';
part 'reminder_dialog.dart';

/// Editor of an agenda entry, a task or a note.
class EntryEditor extends ConsumerStatefulWidget {
  /// Creates an editor for [entry], or for a new entry of [initialKind].
  const EntryEditor({
    super.key,
    this.entry,
    this.scrollController,
    this.reconnectPortal,
    this.notice,
    this.reconcileRead = false,
    required this.initialKind,
    this.initialGroup,
    required this.day,
    this.template,
    this.pasteAction,
  });

  /// Feedback from the background read of the teacher journal.
  final String? notice;

  /// Whether this lesson may refresh while the teacher edits it.
  final bool reconcileRead;

  /// Paste requested by the agenda when opening this draft.
  final LessonClipboardAction? pasteAction;

  /// Entry being edited, or null for a new one.
  final Entry? entry;

  /// Reading position shared by the cached and refreshed versions of an open lesson.
  final ScrollController? scrollController;

  /// Entry copied into a new one, without its school links or identifiers.
  final Json? template;

  /// PRONOTE portal whose connection must be renewed before editing the journal.
  final String? reconnectPortal;

  /// Kind of a new entry.
  final String initialKind;

  /// Class prefilled in a new entry.
  final String? initialGroup;

  /// Day of a new entry.
  final DateTime day;
  @override
  ConsumerState<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends ConsumerState<EntryEditor> with _RepeatSchedule {
  /// Entry as it was opened, or the template of a copy.
  Json get old => widget.entry?.data ?? widget.template ?? {};

  /// Journal of a lesson, edited in its own section.
  late final _LessonJournalDraft journal = _LessonJournalDraft(old: old);

  /// Normalized values as first displayed, before any text controller receives input.
  late final Json initialForm;

  /// Guards asynchronous saves against a change of account.
  late final Session? notebookAtOpen;

  /// Target of the journal shortcut even when the keyboard is open.
  final GlobalKey journalAnchor = GlobalKey();

  /// Prevents overlapping exit prompts during a fast double tap.
  bool leaving = false;

  /// Whether a file transfer is running, which blocks saving.
  bool fileBusy = false;

  /// Opens a text field on the stored value of [key].
  TextEditingController field(String key) => TextEditingController(text: old[key] as String? ?? '');
  @override
  late String kind = widget.initialKind;
  final form = GlobalKey<FormState>();
  final titleFocus = FocusNode();
  late final TextEditingController title = field('title');
  late final group = TextEditingController(
    text: old['group'] as String? ?? (widget.entry == null ? widget.initialGroup : null),
  );
  late final TextEditingController location = field('location');
  late final TextEditingController content = field('content');
  final todoText = TextEditingController();
  late List<Json> todos = [
    for (final t in (old['todos'] as List? ?? [])) Map<String, dynamic>.from(t as Map),
  ];
  @override
  late DateTime start = widget.entry?.start ?? DateTime.tryParse(widget.template?['start'] as String? ?? '')?.toLocal() ?? DateTime(widget.day.year, widget.day.month, widget.day.day, 8);
  late DateTime end = DateTime.tryParse(old['end'] as String? ?? '')?.toLocal() ?? start.add(const Duration(hours: 1));
  late int? minutes = old['reminderMinutes'] as int?;
  int reminderKey = 0;
  late bool done = old['done'] == true;
  bool saving = false;

  /// Inline feedback for the content toolbar, keeping the save button available.
  String clipboardNotice = '';
  late String courseId = old['courseId'] as String? ?? '';
  late String levelId = old['levelId'] as String? ?? '';
  late String chapterId = old['chapterId'] as String? ?? '';
  late bool hidden = old['hidden'] == true;
  bool connectionRestored = false;

  /// Use an existing provider date for display without pinning it on every save.
  late final String initialVisibility = (old['publicationDate'] ?? old['publicationMode'] ?? old['journalPublication'] ?? 'automatic') as String;

  /// Either a visibility mode or an explicit ISO day.
  late String visibility = initialVisibility;

  /// Only a teacher's change should override the next PRONOTE publication date.
  void writeVisibility(Json data) {
    if (visibility == initialVisibility) {
      return;
    }
    data.remove('publicationDate');
    data.remove('publicationMode');
    data[parseDueDate(visibility) == null ? 'publicationMode' : 'publicationDate'] = visibility;
  }

  bool get linkedTimetable => old['fromFeed'] == true || old['schoolId'] != null || old['teacherSubject'] != null || (old['sourceId'] != null && old['sourceSnapshot'] == null);
  late bool hasDeadline = widget.entry?.start != null || widget.template?['start'] != null;

  /// Whether the lesson is linked to a school and stored in an account, so that it can be published in PRONOTE.
  bool get canPublish => kind == 'lesson' && canSendJournal(old) && ref.read(workspaceProvider).session?.local == false;

  @override
  void initState() {
    super.initState();
    notebookAtOpen = ref.read(workspaceProvider).session;
    initialForm = jsonDecode(jsonEncode(formData())) as Json;
    if (widget.pasteAction case final LessonClipboardAction action) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          pasteContent(action);
        }
      });
    }
    final String? zone = ref.read(holidayZoneProvider);
    if (zone != null) {
      loadHolidays(zone);
    }
  }

  /// Use the same values for saving, detecting changes and duplicating an unfinished entry.
  Json formData({bool validate = false}) {
    if (kind == 'course') {
      final Json course = {...old, 'kind': 'course', 'title': title.text.trim()};
      if (levelId.isEmpty) {
        course.remove('levelId');
      } else {
        course['levelId'] = levelId;
      }
      if (chapterId.isEmpty) {
        course.remove('chapterId');
      } else {
        course['chapterId'] = chapterId;
      }
      journal.write(course, validate: validate);
      return course;
    }
    final Json data = {
      ...old,
      'kind': kind,
      'title': linkedTimetable ? old['title'] : title.text.trim(),
      if (kind != 'lesson') 'content': content.text.trim(),
    };
    if (dated) {
      if (!linkedTimetable) {
        data['start'] = start.toUtc().toIso8601String();
        if (kind != 'task') {
          data['end'] = end.toUtc().toIso8601String();
        }
        data['group'] = group.text.trim();
        data['location'] = location.text.trim();
      }
      if (minutes != null) {
        data['reminderMinutes'] = minutes;
      } else {
        data.remove('reminderMinutes');
      }
    }
    if (kind == 'task' && !hasDeadline) {
      data.remove('start');
      data.remove('end');
      data.remove('reminderMinutes');
    }
    if (['lesson', 'meeting', 'council'].contains(kind)) {
      data['todos'] = todos;
    }
    if (kind == 'lesson') {
      if (courseId.isEmpty) {
        data.remove('courseId');
      } else {
        data['courseId'] = courseId;
      }
      data['hidden'] = hidden;
    }
    if (kind == 'lesson' && !journal.readOnly) {
      journal.write(data, validate: validate);
      writeVisibility(data);
    }
    if (kind == 'task' || kind == 'note') {
      data['done'] = done;
    }
    return data;
  }

  /// A pending task and repeat choices also matter before the first save.
  bool get changed => todoText.text.trim().isNotEmpty || (canRepeat && repeatEvery > 0) || !const DeepCollectionEquality().equals(initialForm, formData());

  /// In-progress transfers, focused inputs and unfinished drafts keep their mounted controls.
  bool get hasActiveLessonDraft => saving || fileBusy || ModalRoute.of(context)?.isCurrent == false || FocusScope.of(context).focusedChild != null || changed;

  bool get dated => timedKinds.contains(kind) && (kind != 'task' || hasDeadline);
  @override
  void dispose() {
    titleFocus.dispose();
    journal.dispose();
    for (final TextEditingController c in [title, group, location, content, todoText]) {
      c.dispose();
    }
    super.dispose();
  }

  String sourceTime(String key) {
    final DateTime? value = DateTime.tryParse(old[key] as String? ?? '');
    return value == null ? '' : DateFormat('dd/MM/y · HH:mm', 'fr_FR').format(value.toLocal());
  }

  // Moving the start keeps the event's length, as the web editor does.
  void moveStart(DateTime next) => setState(() {
    end = next.add(end.difference(start));
    start = next;
  });

  void addTodo() {
    final String text = todoText.text.trim();
    if (text.isNotEmpty) {
      todos.add({'id': const Uuid().v4(), 'text': text, 'done': false});
      todoText.clear();
    }
  }

  Future<void> save({bool publish = false}) async {
    if (saving || fileBusy) {
      return;
    }
    if (!validateNotebookForm(form, focus: titleFocus)) {
      return;
    }
    if (linkedTimetable && title.text.trim().isEmpty) {
      feedback(context, translations.editor.titleRequired);
      return;
    }
    if (!linkedTimetable && timedKinds.contains(kind) && !end.isAfter(start) && kind != 'task') {
      feedback(context, translations.editor.endBeforeStart);
      return;
    }
    final Workspace w = ref.read(workspaceProvider);
    setState(() => saving = true);
    try {
      if (w.session != notebookAtOpen) {
        throw StateError(translations.common.notebookChanged);
      }
      addTodo();
      final Json data = formData(validate: true);
      if (kind == 'course') {
        w.save(widget.entry?.id ?? const Uuid().v4(), data, before: widget.entry);
        Navigator.pop(context);
        return;
      }
      bool permission = true;
      if (dated && minutes != null && (widget.entry == null || minutes != old['reminderMinutes'])) {
        try {
          permission = await w.reminders.requestPermission();
        } catch (_) {
          permission = false;
        }
      }
      final String id = widget.entry?.id ?? const Uuid().v4();
      final List<DateTime> following = repeatEvery > 0 ? repeats : const <DateTime>[];
      Entry? base = widget.entry;
      Json toSave = data;
      if (widget.reconcileRead && base != null) {
        final Session? owner = w.session;
        final Entry? current = owner == null ? null : w.store.get(owner.scope, id);
        if (current == null || current.deleted || current.conflict != null || owner != notebookAtOpen) {
          throw StateError(translations.notebook.entryChanged);
        }
        if (current.generation != base.generation) {
          if (current.dirty || !mounted) {
            throw StateError(translations.notebook.entryChanged);
          }
          final ({Json data, bool conflict, bool locked}) merged = mergeLessonDraft(original: old, initialForm: initialForm, edited: data, latest: current.data);
          if (merged.locked) {
            throw StateError(translations.editor.journalNowLocked);
          }
          if (merged.conflict && !await confirmAction(context, title: translations.school.conflictTitle, text: translations.editor.updatedWhileEditing, confirm: translations.editor.keepMyDraft)) {
            return;
          }
          if (!mounted || w.session != owner) {
            return;
          }
          toSave = merged.data;
          base = current;
        }
      }
      if (!mounted || w.session != notebookAtOpen) {
        return;
      }
      if (following.isEmpty || base != null) {
        w.save(id, toSave, before: base);
      } else {
        // Following occurrences share the schedule. Content stays with the first one.
        w.createSeries({
          id: toSave,
          for (final next in following)
            const Uuid().v4(): {
              'kind': kind,
              'title': data['title'],
              'start': next.toUtc().toIso8601String(),
              'end': next.add(end.difference(start)).toUtc().toIso8601String(),
              'group': data['group'],
              'location': data['location'],
              'reminderMinutes': ?data['reminderMinutes'],
              if (kind == 'lesson') 'hidden': false,
            },
        });
      }
      if (mounted) {
        if (publish) {
          await Navigator.pushReplacement(
            context,
            MaterialPageRoute<void>(builder: (_) => JournalPublicationPage(itemId: id)),
          );
          return;
        }
        Navigator.pop(context);
        if (following.isNotEmpty) {
          feedback(
            context,
            kind == 'lesson' ? translations.editor.addedLessons(count: following.length + 1) : translations.editor.addedEvents(count: following.length + 1),
          );
        }
        if (!permission) {
          feedback(
            context,
            translations.editor.savedWithoutNotifications,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        feedback(context, message(e));
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> remove() async {
    if (changed && !await confirmAction(context, title: translations.editor.deleteDraft, confirm: translations.editor.delete)) {
      return;
    }
    if (!mounted || ref.read(workspaceProvider).session != notebookAtOpen) {
      return;
    }
    final Workspace w = ref.read(workspaceProvider);
    final String id = widget.entry!.id;
    try {
      if (kind == 'course' && w.entries.any((e) => !e.deleted && e.data['courseId'] == id)) {
        throw FormatException(translations.courses.linkedCourse);
      }
      w.save(id, old, before: widget.entry, deleted: true);
      // Shown before leaving: the toast belongs to the app, not to this page.
      undoableFeedback(context, translations.editor.deleted, () {
        try {
          w.undoRemove(id);
        } catch (e) {
          if (mounted) {
            feedback(context, message(e));
          }
        }
      });
      Navigator.pop(context);
    } catch (e) {
      feedback(context, message(e));
    }
  }

  /// Copies the current draft, also making its plain text available to other applications.
  Future<void> copyContent() async {
    final Workspace workspace = ref.read(workspaceProvider);
    final Session? session = workspace.session;
    final EventContent copied = kind == 'lesson'
        ? await journal.snapshot(title.text.trim(), workspace, widget.entry?.id)
        : EventContent.snapshot(
            source: title.text.trim(),
            blocks: [
              {
                'title': '',
                'ops': [
                  {'insert': '${content.text}\n'},
                ],
              },
            ],
            assignments: [],
          );
    if (!mounted || workspace.session != session) {
      return;
    }
    final String notice = await _copyEventContent(workspace, copied);
    if (mounted) {
      setState(() => clipboardNotice = notice);
    }
  }

  /// Publishes only when explicitly requested and after the current copy has been applied.
  Future<void> pasteContent(LessonClipboardAction action) async {
    final EventContent? copied = await ref.read(workspaceProvider).eventClipboard.current();
    if (!mounted || copied == null || saving || fileBusy || (kind == 'lesson' && journal.readOnly) || (action.sends && !canPublish)) {
      return;
    }
    if (kind == 'lesson' && copied.schoolFiles && copied.schoolId != old['schoolId']) {
      setState(() => clipboardNotice = translations.editor.librarySameSchool);
      return;
    }
    final bool replace = action.replaces;
    setState(() {
      if (kind == 'lesson') {
        journal.paste(copied, replace: replace);
      } else {
        content.text = replace ? copied.notes : [content.text, copied.notes].where((part) => part.isNotEmpty).join('\n\n');
      }
      clipboardNotice = replace ? translations.editor.contentReplaced : translations.editor.contentPasted;
    });
    if (action.sends) {
      // Validate the pasted fields, not controllers removed by a replacement.
      await WidgetsBinding.instance.endOfFrame;
      if (mounted && canPublish) {
        await save(publish: true);
      }
    }
  }

  /// A separate route keeps the original form intact when the copy closes.
  Future<void> duplicate() async {
    final Json data = formData();
    if (todoText.text.trim().isNotEmpty) {
      data['todos'] = [
        ...todos,
        {'text': todoText.text.trim()},
      ];
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => EntryEditor(
          initialKind: kind == 'council' ? 'meeting' : kind,
          day: start,
          template: copyOfEntry(data),
        ),
      ),
    );
  }

  /// The exit prompt only offers a local save. Publication always needs its own action.
  Future<void> leave() async {
    if (leaving || saving) {
      return;
    }
    if (fileBusy) {
      feedback(context, translations.editor.transferBusy);
      return;
    }
    if (!changed) {
      Navigator.pop(context);
      return;
    }
    leaving = true;
    try {
      FocusScope.of(context).unfocus();
      final _ExitChoice? choice = await showFSheet<_ExitChoice>(
        context: context,
        side: .btt,
        mainAxisMaxRatio: .9,
        builder: (_) => const _ExitSheet(),
      );
      if (!mounted) {
        return;
      }
      if (choice == _ExitChoice.save) {
        await save();
      } else if (choice == _ExitChoice.discard) {
        Navigator.pop(context);
      }
    } finally {
      leaving = false;
    }
  }

  /// Stays in reach while the journal scrolls.
  Widget get saveBar => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: LatteSpace.lg, vertical: LatteSpace.sm),
      child: FButton(
        onPress: saving || fileBusy ? null : save,
        prefix: const Icon(FLucideIcons.check),
        child: Flexible(child: Text(translations.common.save)),
      ),
    ),
  );

  /// Opens the teacher portal to renew the PRONOTE connection.
  Future<void> renewConnection() async {
    final bool ok = await reconnectTeacher(
      context,
      ref.read(workspaceProvider),
      widget.reconnectPortal!,
    );
    if (ok && mounted) {
      setState(() => connectionRestored = true);
    }
  }

  Future<void> customReminder() async {
    final int? custom = await showFDialog<int>(
      context: context,
      builder: (context, style, animation) => _ReminderDialog(animation: animation),
    );
    if (mounted) {
      setState(() {
        if (custom != null) {
          minutes = custom;
        }
        reminderKey++;
      });
    }
  }

  Widget _titleField(String label, {String? hint}) => Padding(
    padding: const EdgeInsets.only(bottom: LatteSpace.lg),
    child: FTextFormField(
      control: FTextFieldControl.managed(controller: title),
      label: Text(label),
      hint: hint,
      focusNode: titleFocus,
      textCapitalization: TextCapitalization.sentences,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      validator: (v) => (v ?? '').trim().isEmpty ? translations.editor.titleRequired : null,
    ),
  );

  /// A freestanding course shares the full agenda journal editor and file controls.
  Widget _courseForm(List<Entry> entries) => SubPage(
    footer: saveBar,
    formKey: form,
    title: widget.entry == null ? translations.courses.newCourse : translations.courses.editCourse,
    actions: [if (widget.entry != null) IconAction(icon: FLucideIcons.trash2, label: translations.courses.delete, onPress: saving || fileBusy ? null : remove)],
    formFields: [_titleField(translations.courses.courseTitle)],
    children: [
      Column(
        spacing: LatteSpace.lg,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CourseSelect(
            label: translations.courses.level,
            empty: translations.courses.unclassified,
            rows: entries.where((e) => !e.deleted && e.kind == 'courseLevel').toList(),
            value: levelId,
            onChanged: (id) => setState(() {
              levelId = id;
              chapterId = '';
            }),
          ),
          CourseSelect(
            label: translations.courses.chapter,
            empty: translations.courses.noChapter,
            rows: entries.where((e) => !e.deleted && e.kind == 'courseChapter' && e.data['levelId'] == levelId).toList(),
            value: chapterId,
            onChanged: (id) => setState(() => chapterId = id),
          ),
          if (widget.entry case final Entry sheet)
            NavigationTile(
              icon: FLucideIcons.calendarDays,
              title: translations.courses.sessionLinks,
              onPress: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => CourseSessionLinks(courseId: sheet.id))),
            ),
        ],
      ),
      _LessonJournalSection(
        draft: journal,
        heading: SectionLabel(text: translations.common.journal),
        start: null,
        itemId: null,
        onBusy: (v) => setState(() => fileBusy = v),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) {
        leave();
      }
    },
    child: _page(),
  );

  /// Builds both standalone plans and dated notebook entries behind the same exit guard.
  Widget _page() {
    final Workspace workspace = ref.watch(workspaceProvider);
    final List<Entry> entries = workspace.entries;
    if (kind == 'course') {
      return _courseForm(entries);
    }
    final Entry? current = entries.where((e) => e.id == widget.entry?.id && !e.deleted).firstOrNull;
    final List<String> groups =
        entries
            .where(
              (e) => !e.deleted && (old['schoolId'] == null || old['schoolId'] == e.data['schoolId']),
            )
            .map((e) => e.data['group'])
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final List<int> choices = <int>{0, 5, 10, 15, 30, 60, 1440, 4320, ?minutes}.toList()..sort();
    final Widget contentHeading = ValueListenableBuilder<EventContent?>(
      valueListenable: workspace.eventClipboard,
      builder: (context, copied, _) => _EventContentHeading(
        label: kind == 'lesson' ? translations.common.journal : translations.common.notes,
        writable: kind != 'lesson' || !journal.readOnly,
        source: copied?.source,
        notice: clipboardNotice,
        onCopy: saving || fileBusy ? null : copyContent,
        canSend: canPublish,
        onPaste: copied == null || saving || fileBusy ? null : pasteContent,
      ),
    );
    final List<Widget> schedule = [
      if (!linkedTimetable)
        _ScheduleFields(
          kind: kind,
          start: start,
          end: end,
          groups: groups,
          group: group,
          location: location,
          onStart: moveStart,
          onEnd: (next) => setState(() => end = next),
        ),
      if (canRepeat) ...[
        _RepeatFields(
          kind: kind,
          every: repeatEvery,
          until: repeatUntil,
          occurrences: repeats,
          clashes: clashes,
          avoidHolidays: avoidHolidays,
          holidayState: holidayState,
          onEvery: (every) => setState(() => repeatEvery = every),
          onUntil: (until) => setState(() => repeatUntil = until),
          onZone: chooseHolidayZone,
          onAvoidHolidays: (avoid) => setState(() => avoidHolidays = avoid),
        ),
        const SizedBox(height: LatteSpace.lg),
      ],
      FSelect<int>(
        key: ValueKey((minutes, reminderKey)),
        label: linkedTimetable ? null : Text(translations.editor.reminder),
        items: {
          translations.editor.noReminder: -1,
          for (final n in choices) reminderLabel(n): n,
          translations.editor.customDelay: -2,
        },
        control: FSelectControl.managed(
          initial: minutes ?? -1,
          onChange: (v) {
            if (v == -2) {
              customReminder();
            } else {
              setState(() => minutes = v == null || v == -1 ? null : v);
            }
          },
        ),
      ),
    ];
    return SubPage(
      footer: saveBar,
      formKey: form,
      scrollController: widget.scrollController,
      title: widget.entry == null ? (widget.template == null ? translations.editor.newEntry : translations.editor.copy) : kinds[kind]!,
      actions: [
        if (kind == 'lesson')
          IconAction(
            icon: FLucideIcons.notebookPen,
            label: translations.editor.jumpJournal,
            onPress: () {
              FocusScope.of(context).unfocus();
              final BuildContext? anchor = journalAnchor.currentContext;
              if (anchor != null) {
                Scrollable.ensureVisible(anchor, duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220), curve: Curves.easeOut);
              }
            },
          ),
        if (widget.entry != null && !linkedTimetable && kind != 'board')
          IconAction(
            icon: FLucideIcons.copy,
            label: translations.editor.duplicate,
            onPress: saving || fileBusy ? null : duplicate,
          ),
        if (widget.entry != null)
          IconAction(
            icon: FLucideIcons.trash2,
            label: translations.editor.delete,
            color: context.palette.danger,
            onPress: saving || fileBusy ? null : remove,
          ),
      ],
      formFields: [
        if (widget.notice case final String text) Text(text, style: TextStyle(color: context.palette.muted)),
        if (widget.reconnectPortal != null && !journal.readOnly) _ReconnectNotice(restored: connectionRestored, onRenew: renewConnection),
        if (widget.entry == null) ...[
          // The agenda adds lessons and events; the memo adds tasks and notes.
          Segmented<String>(
            label: translations.editor.type,
            icons: const {'lesson': FLucideIcons.notebookPen, 'meeting': FLucideIcons.users, 'task': FLucideIcons.listTodo, 'note': FLucideIcons.stickyNote},
            wrapLabels: true,
            expand: true,
            values: {
              if (const ['task', 'note'].contains(widget.initialKind)) ...{
                'task': translations.editor.taskChoice,
                'note': kinds['note']!,
              } else
                for (final key in const ['lesson', 'meeting']) key: kinds[key]!,
            },
            value: kind,
            onChanged: (value) => setState(() => kind = value),
          ),
          const SizedBox(height: LatteSpace.lg),
        ],
        if (kind == 'lesson' && entries.any((e) => !e.deleted && e.kind == 'course')) ...[
          CourseSelect(
            label: translations.courses.link,
            empty: translations.courses.noLink,
            rows: entries.where((e) => !e.deleted && e.kind == 'course').toList(),
            value: courseId,
            onChanged: (id) => setState(() => courseId = id),
          ),
          if (entries.where((e) => !e.deleted && e.id == courseId).firstOrNull case final Entry sheet when !journal.readOnly)
            FButton(
              variant: FButtonVariant.ghost,
              prefix: const Icon(FLucideIcons.plus),
              onPress: fileBusy || saving
                  ? null
                  : () async {
                      final _LessonJournalDraft draft = _LessonJournalDraft(old: sheet.data);
                      try {
                        final EventContent copy = await draft.snapshot(sheet.title, workspace, null);
                        if (mounted && workspace.session == notebookAtOpen) {
                          setState(() {
                            journal.paste(copy, replace: false);
                            clipboardNotice = translations.editor.contentPasted;
                          });
                        }
                      } finally {
                        draft.dispose();
                      }
                    },
              child: Flexible(child: Text(translations.courses.useContent)),
            ),
          const SizedBox(height: LatteSpace.lg),
        ],
        if (linkedTimetable) ...[
          _TimetableSummary(
            title: widget.entry?.timetableTitle ?? title.text,
            start: sourceTime('start'),
            end: sourceTime('end'),
            group: group.text,
            room: location.text,
          ),
          const SizedBox(height: LatteSpace.lg),
        ] else
          _titleField(translations.editor.title, hint: kind == 'lesson' ? translations.editor.titleHint : null),
      ],
      children: [
        if (['lesson', 'meeting', 'council'].contains(kind))
          _EditorSection(
            key: const ValueKey('preparation'),
            title: translations.editor.toPrepare,
            children: [
              _TodoList(
                todos: todos,
                input: todoText,
                onToggle: (todo, done) => setState(() => todo['done'] = done),
                onRemove: (todo) => setState(() => todos.remove(todo)),
                onAdd: () => setState(addTodo),
              ),
            ],
          ),
        if (kind == 'task') ...[
          FCheckbox(
            label: Text(translations.editor.addDue),
            value: hasDeadline,
            onChange: (v) => setState(() => hasDeadline = v),
          ),
          if (hasDeadline) ...[const SizedBox(height: LatteSpace.lg), ...schedule],
        ] else if (dated)
          _EditorSection(
            key: const ValueKey('schedule'),
            title: linkedTimetable ? translations.editor.reminder : translations.editor.scheduleDetails,
            children: schedule,
          ),
        if (widget.entry?.timetableNotice case final String notice) ...[
          const SizedBox(height: LatteSpace.lg),
          NotebookAlert(notice, icon: old['sourceStatus'] == 'cancelled' ? FLucideIcons.calendarX : FLucideIcons.calendarDays),
        ],
        if (kind != 'lesson') ...[
          contentHeading,
          Semantics(
            label: translations.common.notes,
            child: FTextField.multiline(control: FTextFieldControl.managed(controller: content), minLines: 4),
          ),
        ],
        if (kind == 'lesson') ...[
          const SizedBox(height: LatteSpace.lg),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: group,
            builder: (context, value, _) => PreviousLesson(
              group: value.text,
              start: start,
              id: widget.entry?.id,
              schoolId: old['schoolId'] as String?,
            ),
          ),
          _LessonJournalSection(
            draft: journal,
            heading: KeyedSubtree(key: journalAnchor, child: contentHeading),
            start: start,
            itemId: widget.entry?.id,
            onBusy: (busy) => setState(() => fileBusy = busy),
          ),
          _EditorSection(
            key: const ValueKey('visibility'),
            title: translations.editor.visibility,
            // A connected lesson chooses here when its pupils see it.
            initiallyOpen: canPublish,
            children: [
              if (canPublish) ...[
                _PublicationVisibility(
                  value: visibility,
                  start: start,
                  onChanged: (choice) => setState(() => visibility = choice),
                ),
                const SizedBox(height: LatteSpace.lg),
              ],
              FLabel(
                layout: .vertical,
                label: Text(translations.editor.visibilityInAgenda),
                child: Column(
                  crossAxisAlignment: .stretch,
                  children: [
                    FCheckbox(
                      label: Text(translations.editor.hideLesson),
                      description: Text(
                        translations.editor.hideLessonHint,
                      ),
                      value: hidden,
                      onChange: (v) => setState(() => hidden = v),
                    ),
                    if (current != null) ...[
                      const SizedBox(height: LatteSpace.sm),
                      FCheckbox(
                        label: Text(
                          current.timetableTitle == current.title
                              ? translations.editor.hideLessonType(title: current.title)
                              : translations.editor.hideLessonTypeForGroup(title: current.timetableTitle, group: current.data['group'] as String),
                        ),
                        description: Text(
                          switch (current.data['schoolPortal']) {
                            final String portal => translations.editor.hideLessonTypeSchool(school: Uri.tryParse(portal)?.host ?? portal),
                            _ => translations.editor.hideLessonTypeHint,
                          },
                        ),
                        value: current.hiddenByRule,
                        onChange: (value) {
                          try {
                            workspace.setLessonTypeHidden(current, hidden: value);
                          } catch (error) {
                            feedback(context, message(error));
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          _PublicationActions(
            enabled: !saving && !fileBusy,
            portal: switch (Uri.tryParse(old['schoolPortal']?.toString() ?? '')) {
              final Uri portal when portal.scheme == 'https' && portal.host.isNotEmpty && portal.userInfo.isEmpty => portal,
              _ => null,
            },
            onPublish: canPublish ? () => save(publish: true) : null,
          ),
        ],
        if (kind == 'task' || kind == 'note') ...[
          const SizedBox(height: LatteSpace.lg),
          FCheckbox(
            label: Text(translations.common.done),
            value: done,
            onChange: (v) => setState(() => done = v),
          ),
        ],
      ],
    );
  }
}
