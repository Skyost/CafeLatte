import 'dart:convert';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/date_sheet.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/form_validation.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/courses/presentation/course_select.dart';
import 'package:cafe_latte/features/courses/presentation/course_session_links.dart';
import 'package:cafe_latte/features/editor/domain/due_date.dart';
import 'package:cafe_latte/features/editor/domain/event_content.dart';
import 'package:cafe_latte/features/editor/domain/lesson_draft_update.dart';
import 'package:cafe_latte/features/editor/domain/repeat.dart';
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
part 'lesson_journal.dart';
part 'reminder_dialog.dart';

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

/// Result of an editor's background read from its linked teacher account.
typedef LessonObservation = ({Entry entry, String? notice, String? portal});

/// Opens the stored lesson immediately and replaces a pristine form when its fresh revision arrives.
class RefreshingLessonEditor extends StatefulWidget {
  /// Starts with [entry] while [read] retrieves the teacher's current journal.
  const RefreshingLessonEditor({super.key, required this.entry, required this.read, required this.day});

  /// Last version stored on this device.
  final Entry entry;

  /// Scoped read started when the teacher opens this lesson.
  final Future<LessonObservation> read;

  /// Agenda date from which the editor was opened.
  final DateTime day;

  @override
  State<RefreshingLessonEditor> createState() => _RefreshingLessonEditorState();
}

class _RefreshingLessonEditorState extends State<RefreshingLessonEditor> {
  /// Carry the reading position between successive revisions of this open lesson.
  final TrackingScrollController _scroll = TrackingScrollController(keepScrollOffset: false);
  GlobalKey<_EntryEditorState> form = GlobalKey<_EntryEditorState>();
  late Entry displayed = widget.entry;
  LessonObservation? observation;

  @override
  void initState() {
    super.initState();
    widget.read.then((result) {
      if (!mounted) {
        return;
      }
      setState(() {
        observation = result;
        if (result.entry.generation != displayed.generation && !(form.currentState?.hasActiveLessonDraft ?? false)) {
          displayed = result.entry;
          form = GlobalKey<_EntryEditorState>();
        }
      });
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EntryEditor(
    key: form,
    scrollController: _scroll,
    entry: displayed,
    initialKind: displayed.kind,
    day: widget.day,
    reconcileRead: true,
    reconnectPortal: observation?.portal,
    notice: observation?.notice,
  );
}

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

class _EntryEditorState extends ConsumerState<EntryEditor> {
  /// Entry as it was opened, or the template of a copy.
  Json get old => widget.entry?.data ?? widget.template ?? {};

  /// Journal of a lesson, edited in its own section.
  late final _LessonJournalDraft journal = _LessonJournalDraft(old: old);

  /// Normalized values as first displayed, before any text controller receives input.
  late final Json initialForm;
  late final Session? notebookAtOpen;

  /// Whether a file transfer is running, which blocks saving.
  bool fileBusy = false;

  /// Opens a text field on the stored value of [key].
  TextEditingController field(String key) => TextEditingController(text: old[key] as String? ?? '');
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
  bool get linkedTimetable => old['fromFeed'] == true || old['schoolId'] != null || old['teacherSubject'] != null || (old['sourceId'] != null && old['sourceSnapshot'] == null);
  late bool hasDeadline = widget.entry == null || widget.entry!.start != null;

  /// Weeks between two repeated occurrences of a new lesson or event. 0 creates one entry.
  int repeatEvery = 0;
  late DateTime repeatUntil = defaultRepeatEnd(start);
  bool avoidHolidays = true;
  List<SchoolHoliday> holidays = [];
  String holidayState = 'idle';

  /// Whether the lesson is linked to a school and stored in an account, so that it can be published in PRONOTE.
  bool get canPublish => kind == 'lesson' && !journal.readOnly && old['schoolId'] is String && (old['schoolId'] as String).isNotEmpty && ref.read(workspaceProvider).session?.local == false;

  bool get canRepeat => widget.entry == null && (kind == 'lesson' || kind == 'meeting');

  List<DateTime> get allRepeats => canRepeat ? repeatedStarts(start, repeatEvery, repeatUntil) : const [];

  /// Names of the holidays met by the following occurrences, once per occurrence.
  List<String> get clashes => [
    for (final date in allRepeats)
      if (holidayAt(date, holidays) case final SchoolHoliday h) h.name,
  ];

  List<DateTime> get repeats => avoidHolidays && clashes.isNotEmpty
      ? repeatedStarts(
          start,
          repeatEvery,
          repeatUntil,
          skip: (date) => holidayAt(date, holidays) != null,
        )
      : allRepeats;

  @override
  void initState() {
    super.initState();
    notebookAtOpen = ref.read(workspaceProvider).session;
    if (widget.reconcileRead) {
      initialForm = jsonDecode(jsonEncode(lessonForm())) as Json;
    }
    if (widget.pasteAction case final LessonClipboardAction action) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          pasteContent(replace: action == LessonClipboardAction.replace);
        }
      });
    }
    final String? zone = ref.read(holidayZoneProvider);
    if (zone != null) {
      loadHolidays(zone);
    }
  }

  /// Includes local controls and the journal in the same representation used on save.
  Json lessonForm() {
    final Json data = {...old, 'hidden': hidden, 'todos': todos};
    if (courseId.isEmpty) {
      data.remove('courseId');
    } else {
      data['courseId'] = courseId;
    }
    if (minutes == null) {
      data.remove('reminderMinutes');
    } else {
      data['reminderMinutes'] = minutes;
    }
    if (!journal.readOnly) {
      journal.write(data, validate: false);
    }
    return data;
  }

  /// In-progress transfers, focused inputs and unfinished drafts keep their mounted controls.
  bool get hasActiveLessonDraft =>
      saving ||
      fileBusy ||
      todoText.text.isNotEmpty ||
      ModalRoute.of(context)?.isCurrent == false ||
      FocusScope.of(context).focusedChild != null ||
      !const DeepCollectionEquality().equals(initialForm, lessonForm());

  Future<void> loadHolidays(String? zone) async {
    setState(() {
      holidays = [];
      holidayState = zone == null ? 'idle' : 'loading';
    });
    if (zone == null) {
      return;
    }
    try {
      final List<SchoolHoliday> result = await ref.read(schoolHolidaysProvider(zone).future);
      if (mounted && ref.read(holidayZoneProvider) == zone) {
        setState(() {
          holidays = result;
          holidayState = 'ready';
        });
      }
    } catch (_) {
      // Forget the failed download, so that choosing the zone again retries it.
      ref.invalidate(schoolHolidaysProvider(zone));
      if (mounted) {
        setState(() => holidayState = 'error');
      }
    }
  }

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
        journal.write(course);
        w.save(widget.entry?.id ?? const Uuid().v4(), course, before: widget.entry);
        Navigator.pop(context);
        return;
      }
      addTodo();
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
        journal.write(data);
      }
      if (kind == 'task' || kind == 'note') {
        data['done'] = done;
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
      w.save(id, toSave, before: base);
      // Following occurrences share the schedule. Content stays with the first one.
      for (final next in following) {
        w.save(const Uuid().v4(), {
          'kind': kind,
          'title': data['title'],
          'start': next.toUtc().toIso8601String(),
          'end': next.add(end.difference(start)).toUtc().toIso8601String(),
          'group': data['group'],
          'location': data['location'],
          'reminderMinutes': ?data['reminderMinutes'],
          if (kind == 'lesson') 'hidden': false,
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

  /// Pastes into the draft, leaving saving and publication to the teacher.
  Future<void> pasteContent({bool replace = false}) async {
    final EventContent? copied = await ref.read(workspaceProvider).eventClipboard.current();
    if (!mounted || copied == null || saving || fileBusy || (kind == 'lesson' && journal.readOnly)) {
      return;
    }
    if (kind == 'lesson' && copied.schoolFiles && copied.schoolId != old['schoolId']) {
      setState(() => clipboardNotice = translations.editor.librarySameSchool);
      return;
    }
    setState(() {
      if (kind == 'lesson') {
        journal.paste(copied, replace: replace);
      } else {
        content.text = replace ? copied.notes : [content.text, copied.notes].where((part) => part.isNotEmpty).join('\n\n');
      }
      clipboardNotice = replace ? translations.editor.contentReplaced : translations.editor.contentPasted;
    });
  }

  /// Open a new editor prefilled with this entry, to be saved as a separate one.
  void duplicate() => Navigator.pushReplacement(
    context,
    MaterialPageRoute<void>(
      builder: (_) => EntryEditor(
        initialKind: kind == 'council' ? 'meeting' : kind,
        day: start,
        template: copyOfEntry(old),
      ),
    ),
  );

  /// Remembers the holiday zone and loads its calendar.
  void chooseHolidayZone(String? zone) {
    ref.read(holidayZoneProvider.notifier).choose(zone);
    loadHolidays(zone);
  }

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

  String reminderLabel(int n) => n == 0
      ? translations.editor.reminderAtStart
      : n == 1440
      ? translations.editor.reminderDayBefore
      : n == 4320
      ? translations.editor.reminderThreeDays
      : n % 1440 == 0
      ? translations.editor.reminderDays(n: n ~/ 1440)
      : n % 60 == 0
      ? translations.editor.reminderHours(n: n ~/ 60)
      : translations.editor.reminderMinutes(n: n);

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
    formKey: form,
    title: widget.entry == null ? translations.courses.newCourse : translations.courses.editCourse,
    actions: [if (widget.entry != null) IconAction(icon: FLucideIcons.trash2, label: translations.courses.delete, onPress: remove)],
    formFields: [_titleField(translations.courses.courseTitle)],
    children: [
      PaperPanel(
        child: Column(
          spacing: 12,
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
          ],
        ),
      ),
      const SizedBox(height: LatteSpace.lg),
      if (widget.entry case final Entry sheet)
        FButton(
          variant: FButtonVariant.outline,
          prefix: const Icon(FLucideIcons.calendarDays),
          onPress: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => CourseSessionLinks(courseId: sheet.id))),
          child: Text(translations.courses.sessionLinks),
        ),
      const SizedBox(height: LatteSpace.sm),
      _LessonJournalSection(
        draft: journal,
        heading: SectionLabel(text: translations.common.lessonContent),
        start: null,
        itemId: null,
        onBusy: (v) => setState(() => fileBusy = v),
      ),
      const SizedBox(height: LatteSpace.md),
      FButton(onPress: fileBusy || saving ? null : save, prefix: const Icon(FLucideIcons.check), child: Text(translations.common.save)),
    ],
  );

  @override
  Widget build(BuildContext context) {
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
        onPaste: copied == null || saving || fileBusy ? null : pasteContent,
        onReplace: copied == null || saving || fileBusy ? null : () => pasteContent(replace: true),
      ),
    );
    return SubPage(
      formKey: form,
      scrollController: widget.scrollController,
      title: widget.entry == null ? (widget.template == null ? translations.editor.newEntry : translations.editor.copy) : kinds[kind]!,
      actions: [
        if (widget.entry != null && !linkedTimetable && kind != 'board')
          IconAction(
            icon: FLucideIcons.copy,
            label: translations.editor.duplicate,
            onPress: duplicate,
          ),
        if (widget.entry != null)
          IconAction(
            icon: FLucideIcons.trash2,
            label: translations.editor.delete,
            color: context.palette.danger,
            onPress: remove,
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
              child: Text(translations.courses.useContent),
            ),
          const SizedBox(height: LatteSpace.lg),
        ],
        if (linkedTimetable) ...[
          _TimetableSummary(
            title: title.text,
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
        if (['lesson', 'meeting', 'council'].contains(kind)) ...[
          SectionLabel(text: translations.editor.toPrepare),
          _TodoList(
            todos: todos,
            input: todoText,
            onToggle: (todo, done) => setState(() => todo['done'] = done),
            onRemove: (todo) => setState(() => todos.remove(todo)),
            onAdd: () => setState(addTodo),
          ),
        ],
        if (kind == 'task') ...[
          const SizedBox(height: LatteSpace.sm),
          FCheckbox(
            label: Text(translations.editor.addDue),
            value: hasDeadline,
            onChange: (v) => setState(() => hasDeadline = v),
          ),
        ],
        if (dated) ...[
          SectionLabel(
            text: linkedTimetable
                ? translations.editor.reminder
                : kind == 'task'
                ? translations.editor.dueAndReminder
                : translations.editor.scheduleDetails,
          ),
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
        ],
        if (widget.entry?.timetableNotice case final String notice) ...[
          const SizedBox(height: LatteSpace.lg),
          NotebookAlert(notice, icon: old['sourceStatus'] == 'cancelled' ? FLucideIcons.calendarX : FLucideIcons.calendarDays),
        ],
        if (kind != 'lesson') ...[
          const SizedBox(height: LatteSpace.lg),
          if (dated) ...[
            contentHeading,
            Semantics(
              label: translations.common.notes,
              child: FTextField.multiline(control: FTextFieldControl.managed(controller: content), minLines: 4),
            ),
          ] else
            _EditorField(controller: content, label: translations.common.notes, lines: 4),
        ],
        if (kind == 'lesson') ...[
          _LessonJournalSection(
            draft: journal,
            heading: contentHeading,
            start: start,
            itemId: widget.entry?.id,
            onBusy: (busy) => setState(() => fileBusy = busy),
          ),
          const SizedBox(height: LatteSpace.xl),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: group,
            builder: (context, value, _) => PreviousLesson(
              group: value.text,
              start: start,
              id: widget.entry?.id,
              schoolId: old['schoolId'] as String?,
            ),
          ),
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
              label: Text(translations.editor.hideLessonType(title: current.title)),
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
        if (kind == 'task' || kind == 'note') ...[
          const SizedBox(height: LatteSpace.sm),
          FCheckbox(
            label: Text(translations.common.done),
            value: done,
            onChange: (v) => setState(() => done = v),
          ),
        ],
        const SizedBox(height: LatteSpace.xxl),
        _SaveActions(
          enabled: !saving && !fileBusy,
          portal: switch (Uri.tryParse(old['schoolPortal']?.toString() ?? '')) {
            final Uri portal when portal.scheme == 'https' && portal.host.isNotEmpty && portal.userInfo.isEmpty => portal,
            _ => null,
          },
          onSave: save,
          onPublish: canPublish ? () => save(publish: true) : null,
        ),
      ],
    );
  }
}
