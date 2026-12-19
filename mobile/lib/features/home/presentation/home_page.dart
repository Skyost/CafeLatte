import 'dart:async';
import 'dart:typed_data';

import 'package:cafe_latte/core/network/api_exception.dart';
import 'package:cafe_latte/core/utils/background.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/core/utils/text.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/theme/text_scale.dart';
import 'package:cafe_latte/design/widgets/bookmark.dart';
import 'package:cafe_latte/design/widgets/date_sheet.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/navigation_tile.dart';
import 'package:cafe_latte/design/widgets/notebook_tab_body.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/progress_dialog.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/features/account/presentation/synchronisation_page.dart';
import 'package:cafe_latte/features/agenda/domain/agenda_pdf.dart';
import 'package:cafe_latte/features/agenda/domain/agenda_range.dart';
import 'package:cafe_latte/features/agenda/domain/lesson_time.dart';
import 'package:cafe_latte/features/agenda/domain/week_days.dart';
import 'package:cafe_latte/features/agenda/presentation/agenda_filters.dart';
import 'package:cafe_latte/features/agenda/presentation/lesson_clipboard_sheet.dart';
import 'package:cafe_latte/features/agenda/presentation/week_agenda.dart';
import 'package:cafe_latte/features/agenda/presentation/week_preparation_sheet.dart';
import 'package:cafe_latte/features/backup/presentation/annual_reset_notice.dart';
import 'package:cafe_latte/features/board/presentation/board_page.dart';
import 'package:cafe_latte/features/bookmarks/presentation/bookmark_list.dart';
import 'package:cafe_latte/features/courses/presentation/course_library_view.dart';
import 'package:cafe_latte/features/editor/domain/event_content.dart';
import 'package:cafe_latte/features/editor/presentation/entry_editor.dart';
import 'package:cafe_latte/features/holidays/data/school_holidays.dart';
import 'package:cafe_latte/features/holidays/domain/school_holidays_providers.dart';
import 'package:cafe_latte/features/journal/domain/journal_status.dart';
import 'package:cafe_latte/features/journal/presentation/journal_conflicts.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/notebook/presentation/notebook_split.dart';
import 'package:cafe_latte/features/reminders/data/reminders.dart';
import 'package:cafe_latte/features/reminders/domain/reminder_scheduler.dart';
import 'package:cafe_latte/features/search/presentation/search_page.dart';
import 'package:cafe_latte/features/settings/presentation/settings_page.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show DateUtils, MaterialPageRoute, RefreshIndicator;

part 'home_widgets.dart';

/// Titles of the home tabs.
final List<String> tabs = [translations.common.agenda, translations.common.memo, translations.common.classBoard, translations.home.myLinks, translations.courses.title];

/// Icons of the home tabs.
const List<IconData> tabIcons = [
  FLucideIcons.calendarDays,
  FLucideIcons.stickyNote,
  FLucideIcons.monitor,
  FLucideIcons.link2,
  FLucideIcons.bookOpen,
];

/// The notebook's home: agenda, notes, class screens and links.
class AgendaHome extends ConsumerStatefulWidget {
  /// Creates the home page.
  const AgendaHome({super.key});
  @override
  ConsumerState<AgendaHome> createState() => _AgendaHomeState();
}

class _AgendaHomeState extends ConsumerState<AgendaHome> with WidgetsBindingObserver {
  int tab = 0;
  final bookmarks = GlobalKey<BookmarkListState>();

  /// An explicit date takes precedence over the automatic day or week selection.
  DateTime? selectedDay;
  String? school;
  String? group;
  bool history = false;
  bool exporting = false;

  /// Choice of weekly layout, independent of the selected date and filters.
  bool weekList = false;

  /// Selection in the wide day and memo lists.
  String? selectedId;

  /// Keeps the time marker current while leaving the agenda open.
  Timer? minuteTimer;

  /// Recompute on minute boundaries without triggering network requests.
  void trackMinute() {
    minuteTimer?.cancel();
    final DateTime now = clock.now();
    minuteTimer = Timer(Duration(seconds: 60 - now.second, milliseconds: -now.millisecond), () {
      if (tab == 0 && !history && ModalRoute.of(context)?.isCurrent == true) {
        setState(() {});
      }
      trackMinute();
    });
  }

  late final Reminders reminders;
  bool handlingReminder = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    trackMinute();
    reminders = ref.read(workspaceProvider).reminders.reminders;
    reminders.opened.addListener(queueReminder);
    queueReminder();
  }

  @override
  void dispose() {
    reminders.opened.removeListener(queueReminder);
    minuteTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Deliver cold starts after the first frame, and foreground taps on the same navigator.
  void queueReminder() {
    if (reminders.opened.value == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        runInBackground(openReminder, name: 'reminder');
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> openReminder() async {
    final ReminderTarget? target = reminders.opened.value;
    if (target == null || handlingReminder || openingCourse) {
      return;
    }
    reminders.opened.value = null;
    final Workspace workspace = ref.read(workspaceProvider);
    if (workspace.session?.scope != target.scope) {
      feedback(context, translations.home.reminderOtherNotebook);
      return;
    }
    final Entry? entry = workspace.entries.where((e) => e.id == target.id).firstOrNull;
    if (entry == null || entry.deleted || entry.hidden || entry.data['sourceStatus'] == 'cancelled') {
      feedback(context, translations.home.reminderMissing);
      return;
    }
    setState(() {
      tab = 0;
      if (entry.start case final DateTime start) {
        selectedDay = DateUtils.dateOnly(start);
      }
      history = false;
      school = null;
      group = null;
    });
    handlingReminder = true;
    try {
      await edit(entry);
    } finally {
      handlingReminder = false;
      if (mounted) {
        queueReminder();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      trackMinute();
      setState(() {});
      final Workspace w = ref.read(workspaceProvider);
      runInBackground(w.refreshDeviceAgenda, name: 'device-agenda');
      runInBackground(w.sync, name: 'sync');
    } else {
      minuteTimer?.cancel();
    }
  }

  bool openingCourse = false;
  bool showHidden = false;

  /// Confirmation of the previous copy, dismissed before showing the next lesson's actions.
  FToasterEntry? copyNotice;

  /// Opens clipboard actions for the lesson under the teacher's finger.
  Future<void> lessonActions(Entry entry) async {
    copyNotice?.dismiss();
    copyNotice = null;
    final Workspace workspace = ref.read(workspaceProvider);
    final Session? session = workspace.session;
    await workspace.eventClipboard.current();
    if (!mounted || workspace.session != session) {
      return;
    }
    final LessonClipboardAction? action = await showLessonClipboard(context, entry, workspace.eventClipboard, connected: session?.local == false);
    if (!mounted || workspace.session != session || action == null) {
      return;
    }
    final Entry? current = workspace.entries.where((row) => row.id == entry.id && !row.deleted).firstOrNull;
    if (current != null) {
      await edit(current, null, action);
    }
  }

  /// Opens the current version of a lesson before editing or transferring its journal.
  Future<void> edit([Entry? selected, DateTime? initialDay, LessonClipboardAction? clipboardAction]) async {
    Entry? entry = selected;
    if (openingCourse) {
      return;
    }
    final Workspace w = ref.read(workspaceProvider);
    final Session? session = w.session;
    String? reconnectPortal;
    Future<LessonObservation>? refresh;
    if (entry != null && entry.kind == 'lesson' && entry.data['schoolId'] != null && !entry.dirty && entry.conflict == null && session != null && !session.local) {
      final Entry opened = entry;
      Future<LessonObservation> read() async {
        try {
          final Json result = await w.readLesson(session, opened.id);
          final Entry fresh = w.store.get(session.scope, opened.id) ?? opened;
          String? notice;
          if (!journalIsReadOnly(result['journalAccess'] ?? fresh.data['journalAccess'])) {
            notice = result['journalMissing'] == true
                ? translations.school.journalMissing
                : switch (result['categoryState']) {
                    'stale' => translations.home.categoryRead,
                    'rateLimited' => translations.home.pronoteRateLimited,
                    'unknown' => translations.home.categoryUnread,
                    _ => null,
                  };
          }
          return (entry: fresh, notice: notice, portal: null);
        } catch (error) {
          final String? portal = error is ApiException ? error.reconnectPortal : null;
          return (entry: opened, notice: portal == null ? message(error) : null, portal: portal);
        }
      }

      refresh = read();
      if (clipboardAction != null) {
        openingCourse = true;
        try {
          final LessonObservation result = await runWithProgress(context, label: translations.home.openingLesson, task: () => refresh!);
          if (!mounted || w.session != session) {
            return;
          }
          entry = result.entry;
          reconnectPortal = result.portal;
          if (result.notice != null) {
            feedback(context, result.notice!);
          }
        } finally {
          openingCourse = false;
          if (mounted) {
            queueReminder();
          }
        }
        refresh = null;
      }
    }
    if (entry != null && clipboardAction == LessonClipboardAction.copy) {
      final String notice = await copyStoredLesson(w, entry);
      if (mounted && w.session == session) {
        copyNotice = showFToast(context: context, title: Text(notice), alignment: FToastAlignment.bottomCenter);
      }
      return;
    }
    if (entry?.kind == 'board' || (entry == null && tab == 2)) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BoardPage(entry: entry, onOpenLesson: edit),
        ),
      );
      return;
    }
    final Entry? initial = entry;
    final Future<LessonObservation>? background = refresh;
    final DateTime day = initialDay ?? initial?.start ?? selectedDay ?? clock.now();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => initial != null && background != null
            ? RefreshingLessonEditor(entry: initial, read: background, day: day)
            : EntryEditor(
                reconnectPortal: reconnectPortal,
                pasteAction: clipboardAction,
                entry: initial,
                initialKind: initial?.kind ?? (tab == 1 ? 'task' : 'lesson'),
                initialGroup: tab == 0 ? group : null,
                day: day,
              ),
      ),
    );
  }

  /// Search the notebook, then show the chosen entry where it lives.
  Future<void> search() async {
    final Entry? entry = await Navigator.push<Entry>(
      context,
      MaterialPageRoute(builder: (_) => const SearchPage()),
    );
    if (entry == null || !mounted) {
      return;
    }
    if (entry.kind == 'course') {
      setState(() => tab = 4);
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => EntryEditor(initialKind: 'course', entry: entry, day: clock.now()),
        ),
      );
      return;
    }
    final DateTime? start = entry.start;
    setState(() {
      if (entry.kind == 'board') {
        tab = 2;
      } else if (start != null && entry.kind != 'task') {
        tab = 0;
        selectedDay = DateUtils.dateOnly(start);
        history = false;
        school = null;
        group = null;
      } else {
        tab = 1;
      }
    });
    await edit(entry);
  }

  Future<void> pickDay(DateTime day) async {
    final DateTime? date = await pickDate(context, day);
    if (date != null && mounted) {
      setState(() => selectedDay = date);
    }
  }

  DateTime shift(DateTime d, int offset) => DateTime(d.year, d.month, d.day + offset);

  Future<void> exportPdf(
    DateTime day,
    List<Entry> visible,
    bool isWeek,
    String filters,
    List<DateTime>? weekColumns,
  ) async {
    final AgendaPdf agenda = AgendaPdf(day: day, week: isWeek, entries: visible, filter: filters, weekColumns: weekColumns);
    setState(() => exporting = true);
    try {
      final Uint8List bytes = await runWithProgress(context, label: translations.home.preparingPdf, task: agenda.render);
      if (!mounted) {
        return;
      }
      await FilePicker.saveFile(
        fileName: agenda.fileName,
        bytes: bytes,
        mimeType: 'application/pdf',
      );
    } catch (_) {
      if (mounted) {
        feedback(context, translations.home.pdfFailed);
      }
    } finally {
      if (mounted) {
        setState(() => exporting = false);
      }
    }
  }

  String noteDetails(Entry e) => [
    if (e.start != null) DateFormat('d MMMM à HH:mm', 'fr_FR').format(e.start!),
    if ((e.data['content'] ?? '') != '') e.data['content'] as String,
  ].join('\n');

  void toggleDone(Entry e) {
    try {
      ref.read(workspaceProvider).save(e.id, {
        ...e.data,
        'done': e.data['done'] != true,
      }, before: e);
    } catch (error) {
      feedback(context, message(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final Workspace w = ref.watch(workspaceProvider);
    final List<Entry> notebook = w.entries;
    final List<Entry> active = notebook.where((e) => !e.deleted && e.kind != 'lessonVisibility').toList();
    final bool hasHidden = active.any((e) => e.hidden);
    final List<Entry> entries = active.where((e) => showHidden || !e.hidden).toList();
    final List<String> schools = active.map((e) => e.data['schoolPortal']).whereType<String>().where((s) => s.isNotEmpty).toSet().toList()..sort();
    final String? portal = schools.length > 1 && schools.contains(school) ? school : null;
    final List<String> groups = agendaClasses(active, portal);
    final String? filter = groups.contains(group) ? group : null;
    bool matchesAgendaFilters(Entry e) => (portal == null || e.data['schoolPortal'] == portal) && (filter == null || e.kind == 'lesson' && e.data['group'] == filter);
    final bool weekly = ref.watch(weeklyAgendaProvider);
    final bool showWeek = tab == 0 && weekly && !history;
    final DateTime now = clock.now();
    final bool split = (tab == 1 || tab == 0 && !showWeek && !history) && NotebookSplit.fits(context);
    final bool hideEmptyWeekends = showWeek && w.store.hideEmptyWeekends;
    final DateTime day = selectedDay ?? firstVisibleAgendaDay(now, entries, hideEmptyWeekends: hideEmptyWeekends);
    final DateTime monday = shift(day, 1 - day.weekday);
    final DateTime cutoff = showWeek ? shift(monday, 7) : shift(day, 1);
    final List<Entry> visible =
        entries.where((entry) {
          if (tab == 1) {
            return entry.kind == 'note' || entry.kind == 'task';
          }
          if (tab == 2) {
            return entry.kind == 'board';
          }
          final DateTime? start = entry.start;
          if (start == null || !matchesAgendaFilters(entry)) {
            return false;
          }
          if (showWeek) {
            // Include overnight events starting before Monday.
            return timedKinds.contains(entry.kind) && start.isBefore(cutoff) && (!start.isBefore(monday) || occursOn(entry, monday));
          }
          return history ? entry.kind == 'lesson' && start.isBefore(cutoff) : occursOn(entry, day);
        }).toList()..sort((a, b) {
          if (tab == 0) {
            return compareSchedule(a, b, newestFirst: history);
          }
          if (tab == 1 && (a.data['done'] == true) != (b.data['done'] == true)) {
            return a.data['done'] == true ? 1 : -1;
          }
          final int chronology = (a.start?.millisecondsSinceEpoch ?? 0).compareTo(
            b.start?.millisecondsSinceEpoch ?? 0,
          );
          if (chronology == 0) {
            return a.title.compareTo(b.title);
          }
          return chronology;
        });
    final List<DateTime> weekColumns = showWeek ? weekDays(monday, entries, hideEmptyWeekends: hideEmptyWeekends) : [];
    final String? zone = tab == 0 && !history ? ref.watch(holidayZoneProvider) : null;
    final List<SchoolHoliday> vacations = zone == null ? [] : ref.watch(schoolHolidaysProvider(zone)).asData?.value ?? [];
    final Map<String, String> publicDays = tab == 0 && !history ? ref.watch(publicHolidaysProvider).asData?.value ?? {} : {};
    AgendaHoliday holidayFor(DateTime date) {
      final String? vacation = holidayAt(DateTime(date.year, date.month, date.day, 12), vacations)?.name;
      final String? publicHoliday = publicDays[DateFormat('yyyy-MM-dd').format(date)];
      return (
        vacation: vacation != null,
        label: [?vacation, if (publicHoliday != null) translations.holidays.dayLabel(name: publicHoliday)].join(' — '),
      );
    }

    final AgendaHoliday dayHoliday = holidayFor(day);
    final int notes = notebook.where((e) => e.conflict != null).length;
    final bool local = w.session?.local ?? true;

    /// Opens preparation for the displayed week and the active class and school.
    Future<void> prepareWeek() => showWeekPreparation(context, monday: monday, showHidden: showHidden, matches: matchesAgendaFilters);

    final bool showTimes = tab == 0 && !history && (!showWeek || weekList);
    final ({Entry? current, Entry? next}) times = showTimes ? lessonTimes(visible, now) : (current: null, next: null);
    final Entry? selected = !split ? null : visible.where((e) => e.id == selectedId).firstOrNull ?? times.current ?? times.next ?? visible.firstOrNull;
    final DateTime? lastSync = local || tab != 0 ? null : w.store.lastSync(w.session!.scope);

    /// Selecting a row on a tablet previews its current local contents.
    void select(Entry entry) {
      if (split) {
        setState(() => selectedId = entry.id);
      } else {
        edit(entry);
      }
    }

    /// The daily and weekly lists share the same actions and time indicators.
    AgendaTile tile(Entry entry, DateTime date) => AgendaTile(
      entry: entry,
      selected: selected?.id == entry.id,
      status: !DateUtils.isSameDay(now, date)
          ? null
          : times.current?.id == entry.id
          ? translations.agenda.now
          : times.next?.id == entry.id
          ? translations.agenda.upNext
          : null,
      showSchool: schools.length > 1,
      onLongPress: entry.kind == 'lesson' ? () => lessonActions(entry) : null,
      onPress: () => select(entry),
    );

    void showDay(DateTime date) => setState(() {
      selectedDay = date;
      ref.read(weeklyAgendaProvider.notifier).choose(weekly: false);
    });

    final List<Widget> content = [
      _NoticeBanner(notes: notes),
      if (!local && tab == 0) AnnualResetNotice(origin: w.session!.origin),
      if (tab == 0) ...[
        AgendaToolbar(
          schools: schools,
          school: portal,
          group: filter,
          classesFor: (s) => agendaClasses(active, s),
          onChanged: (s, g) => setState(() {
            school = s;
            group = g;
          }),
          range: Segmented<String>(
            expand: true,
            wrapLabels: true,
            fitLabels: true,
            minimumChoiceWidth: 78,
            label: translations.common.agendaView,
            values: {
              'day': translations.common.day,
              'week': translations.common.week,
              'history': translations.home.history,
            },
            value: history ? 'history' : (weekly ? 'week' : 'day'),
            onChanged: (v) => setState(() {
              history = v == 'history';
              ref.read(weeklyAgendaProvider.notifier).choose(weekly: v == 'week');
            }),
          ),
          commands: [
            if (showWeek) (icon: FLucideIcons.clipboardCheck, label: translations.editor.toPrepare, onPress: prepareWeek),
            if (hasHidden || showHidden)
              (
                icon: showHidden ? FLucideIcons.eyeOff : FLucideIcons.eye,
                label: showHidden ? translations.home.hideHidden : translations.home.showHidden,
                onPress: () => setState(() => showHidden = !showHidden),
              ),
            if (!history)
              (
                icon: FLucideIcons.fileDown,
                label: translations.home.exportPdf,
                onPress: exporting ? null : () => exportPdf(day, visible, showWeek, [if (portal != null) agendaSchoolName(portal), ?filter].join(' · '), hideEmptyWeekends ? weekColumns : null),
              ),
            if (!local) (icon: FLucideIcons.refreshCw, label: translations.home.sync, onPress: w.syncing ? null : () => w.sync(refreshCourses: true)),
          ],
        ),
        if (lastSync != null)
          Padding(
            padding: const EdgeInsets.only(top: LatteSpace.xs),
            child: Text(
              DateUtils.isSameDay(now, lastSync)
                  ? translations.agenda.lastSynced(time: DateFormat.Hm('fr_FR').format(lastSync))
                  : translations.agenda.lastSyncedOn(date: DateFormat.yMd('fr_FR').format(lastSync), time: DateFormat.Hm('fr_FR').format(lastSync)),
              style: TextStyle(color: context.palette.muted, fontSize: LatteTextSize.xs),
            ),
          ),
        const SizedBox(height: LatteSpace.md),
        _WeekStrip(
          day: day,
          monday: monday,
          showDays: !showWeek,
          holidayFor: holidayFor,
          hasEvent: (d) => entries.any(
            (e) => occursOn(e, d) && matchesAgendaFilters(e) && (!history || e.kind == 'lesson'),
          ),
          onSelect: (d) => setState(() => selectedDay = d),
          onShift: (offset) => setState(() => selectedDay = shift(day, offset)),
          onPick: () => pickDay(day),
        ),
        const SizedBox(height: LatteSpace.md),
        if (showWeek)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: LatteSpace.xs,
            children: [
              SizedBox(
                width: context.textWidth(188),
                child: Segmented<bool>(
                  expand: true,
                  label: translations.agenda.weekDisplay,
                  icons: const {false: FLucideIcons.calendarDays, true: FLucideIcons.list},
                  values: {false: translations.agenda.grid, true: translations.agenda.list},
                  value: weekList,
                  onChanged: (value) => setState(() => weekList = value),
                ),
              ),
              if (selectedDay != null)
                FButton(
                  variant: .outline,
                  size: .sm,
                  mainAxisSize: .min,
                  onPress: () => setState(() => selectedDay = null),
                  child: Flexible(child: Text(translations.common.today)),
                ),
            ],
          )
        else
          _DayHeading(
            title: history ? translations.home.lessonsOn(day: DateFormat('d MMMM', 'fr_FR').format(day)) : capitalized(DateFormat('EEEE d MMMM', 'fr_FR').format(day)),
            count: (history ? translations.home.lessonCount : translations.home.eventCount)(n: visible.length),
            onToday: selectedDay == null ? null : () => setState(() => selectedDay = null),
          ),
        if (!showWeek && dayHoliday.label.isNotEmpty) AgendaHolidayBadge(holiday: dayHoliday),
        const SizedBox(height: LatteSpace.md),
      ],
      if (showWeek) ...[
        if (weekList)
          for (final date in weekColumns)
            _WeekDayList(
              date: date,
              holiday: holidayFor(date),
              onDay: () => showDay(date),
              rows: [
                for (final entry in visible)
                  if (occursOn(entry, date)) tile(entry, date),
              ],
            )
        else
          WeekAgenda(
            days: weekColumns,
            selected: day,
            holidayFor: holidayFor,
            entries: visible,
            onEdit: edit,
            onActions: lessonActions,
            onDay: showDay,
          ),
        const SizedBox(height: LatteSpace.md),
        NavigationTile(
          icon: FLucideIcons.clipboardCheck,
          title: translations.editor.toPrepare,
          onPress: prepareWeek,
        ),
        const SizedBox(height: LatteSpace.md),
        FCheckbox(
          label: Text(translations.agenda.hideEmptyWeekends),
          value: hideEmptyWeekends,
          onChange: (value) => setState(() => w.store.setHideEmptyWeekends(value)),
        ),
      ] else if (visible.isEmpty && tab < 3)
        EmptyPanel(
          icon: tabIcons[tab],
          title: [
            if (history) translations.home.emptyHistory else if (filter == null) translations.home.emptyDay else translations.home.emptyGroup,
            translations.home.emptyNotes,
            translations.home.emptyBoards,
          ][tab],
          text: [
            if (history) translations.home.emptyFilteredHint else translations.home.emptyDayHint,
            translations.home.emptyNotesHint,
            translations.home.emptyBoardsHint,
          ][tab],
        )
      else if (tab == 0 && history)
        FTileGroup(
          children: [
            for (final e in visible)
              AgendaTile(
                entry: e,
                showDate: true,
                showSchool: schools.length > 1,
                onLongPress: e.kind == 'lesson' ? () => lessonActions(e) : null,
                onPress: () => edit(e),
              ),
          ],
        )
      else if (tab == 0)
        for (final (index, (name, list)) in services(visible, day).indexed) ...[
          ServiceHeading(text: name, first: index == 0),
          FTileGroup(
            children: [
              for (final e in list) tile(e, day),
            ],
          ),
        ]
      else if (tab == 1) ...[
        _NotesAndTasks(
          entries: visible,
          details: noteDetails,
          onEdit: select,
          selectedId: selected?.id,
          onToggle: toggleDone,
        ),
      ] else
        FTileGroup(
          children: [
            for (final e in visible)
              FTile(
                onPress: () => edit(e),
                prefix: const Icon(FLucideIcons.monitor),
                title: Text(e.title),
                suffix: const Icon(FLucideIcons.chevronRight),
              ),
          ],
        ),
    ];

    Widget contentView = _HomeBody(showLinks: tab == 3, bookmarks: bookmarks, agenda: tab == 0, children: content);
    if (tab == 0 && !local) {
      contentView = RefreshIndicator(
        onRefresh: () => w.sync(refreshCourses: true),
        color: context.palette.espresso,
        backgroundColor: context.palette.page,
        child: contentView,
      );
    }
    if (tab == 0 && !showWeek && !history) {
      contentView = _SwipeDay(onShift: (offset) => setState(() => selectedDay = shift(day, offset)), child: contentView);
    }
    if (selected != null) {
      contentView = NotebookSplit(
        list: contentView,
        entry: selected,
        onEdit: () => edit(selected),
      );
    }
    final Widget body = Column(
      children: [
        if (w.syncing) const FProgress(),
        Expanded(child: contentView),
      ],
    );
    return FScaffold(
      header: FHeader(
        style: headerStyle,
        title: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(tabs[tab])),
        suffixes: [
          if (tab == 0 || split) _HeaderAction(icon: FLucideIcons.plus, label: translations.home.add, onPress: () => edit(null, day)),
          _HeaderAction(icon: FLucideIcons.search, label: translations.common.search, onPress: search),
          _HeaderAction(
            icon: FLucideIcons.settings,
            label: translations.settings.title,
            onPress: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SettingsPage())),
          ),
        ],
      ),
      footer: FBottomNavigationBar(
        index: tab,
        safeAreaBottom: true,
        onChange: (i) => setState(() => tab = i),
        children: [
          for (var i = 0; i < tabs.length; i++)
            FBottomNavigationBarItem(
              icon: Icon(tabIcons[i]),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text([translations.common.agenda, translations.common.memo, translations.common.board, translations.home.links, translations.courses.shortTitle][i]),
              ),
            ),
        ],
      ),
      child: tab == 4
          ? const CourseLibraryView()
          : tab == 0 || split
          ? body
          : NotebookTabBody(
              addLabel: switch (tab) {
                2 => translations.common.newBoard,
                3 => translations.common.addLink,
                _ => translations.home.add,
              },
              addIcon: tab == 3 ? FLucideIcons.link2 : FLucideIcons.plus,
              onAdd: () => tab == 3 ? bookmarks.currentState?.change() : edit(null, day),
              child: body,
            ),
    );
  }
}
