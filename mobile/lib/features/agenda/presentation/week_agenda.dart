import 'dart:math';

import 'package:cafe_latte/core/utils/text.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/theme/text_scale.dart';
import 'package:cafe_latte/design/widgets/bookmark.dart';
import 'package:cafe_latte/features/agenda/domain/timetable_layout.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show DateUtils;

/// Splits a day like a café service: morning, afternoon and evening. Events carried over from the
/// previous day open the morning.
List<(String, List<Entry>)> services(List<Entry> entries, DateTime day) {
  final List<String> names = [translations.agenda.morning, translations.agenda.afternoon, translations.agenda.evening];
  final List<List<Entry>> groups = [for (final _ in names) <Entry>[]];
  for (final e in entries) {
    final DateTime? start = e.start;
    final int hour = start == null || start.isBefore(day) ? 0 : start.hour;
    groups[hour < 12 ? 0 : (hour < 18 ? 1 : 2)].add(e);
  }
  return [
    for (final (i, list) in groups.indexed)
      if (list.isNotEmpty) (names[i], list),
  ];
}

/// One agenda row, shared by the day, week and history lists.
class AgendaTile extends StatelessWidget with FTileMixin {
  /// Creates the row of [entry].
  const AgendaTile({
    super.key,
    required this.entry,
    required this.onPress,
    this.onLongPress,
    this.showDate = false,
    this.showSchool = false,
    this.status,
    this.selected = false,
  });

  /// Entry shown in the row.
  final Entry entry;

  /// Opens the entry.
  final VoidCallback onPress;

  /// Opens clipboard actions when this is a lesson in the editable agenda.
  final VoidCallback? onLongPress;

  /// Current or upcoming lesson, when viewing today.
  final String? status;

  /// Whether this row is open in the adjacent detail pane.
  final bool selected;

  /// Whether the date precedes the details, for lists that span several days.
  final bool showDate;

  /// Whether the school is part of the details, when the notebook spans several schools.
  final bool showSchool;

  @override
  Widget build(BuildContext context) {
    final DateTime? start = entry.start;
    final bool stackTime = MediaQuery.sizeOf(context).width < context.textWidth(268);
    final String details = [
      if (showDate && start != null) DateFormat('d MMM y', 'fr_FR').format(start),
      if (entry.agendaKind != translations.common.lessons || (entry.data['group'] as String? ?? '').isEmpty) entry.agendaKind,
      if (entry.timetableNotice case final String notice) notice,
      if (showSchool && entry.data['schoolPortal'] is String) Uri.parse(entry.data['schoolPortal'] as String).host,
      if (entry.data['group'] case final String group when group.isNotEmpty) group,
      if (entry.data['location'] case final String room when room.isNotEmpty) room,
    ].join(' · ');
    final int remaining = (entry.data['todos'] as List? ?? []).whereType<Map<dynamic, dynamic>>().where((task) => task['done'] != true).length;
    final List<String> extra = [
      if (entry.data['lessonTitle'] case final String title when title.isNotEmpty) title,
      if (entry.hidden) translations.agenda.hiddenLesson,
      if (remaining > 0 && entry.data['sourceStatus'] != 'cancelled') translations.agenda.preparations(n: remaining),
    ];
    final Widget? time = start == null
        ? null
        : Text(
            DateFormat.Hm('fr_FR').format(start),
            softWrap: false,
            style: TextStyle(color: context.palette.espresso, fontWeight: LatteWeight.bold),
          );
    return FTile(
      selected: selected,
      onPress: onPress,
      onLongPress: onLongPress,
      onSecondaryPress: onLongPress,
      // Preserve the full text column on small screens with enlarged type.
      prefix: stackTime ? null : SizedBox(width: context.textWidth(52), child: time),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (stackTime) ?time,
          if (status != null)
            Text(
              status!,
              style: TextStyle(color: context.palette.crema, fontSize: LatteTextSize.sm, fontWeight: LatteWeight.bold),
            ),
          Text(
            entry.timetableTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: entry.data['sourceStatus'] == 'cancelled' ? const TextStyle(decoration: TextDecoration.lineThrough) : null,
          ),
        ],
      ),
      subtitle: Text([details, ...extra].join('\n'), softWrap: true, overflow: TextOverflow.visible),
      suffix: Icon(selected ? FLucideIcons.bookOpen : FLucideIcons.chevronRight),
    );
  }
}

/// Visible calendar description and whether its date falls within the chosen school vacation zone.
typedef AgendaHoliday = ({String label, bool vacation});

/// The same pair of colors identifies each holiday in the agenda and its day selector.
extension AgendaHolidayColors on AgendaHoliday {
  /// Text and marker color against [surface] in [palette].
  Color ink(LattePalette palette) => vacation ? palette.vacationMark : palette.roast;

  /// Surface behind a calendar annotation in [palette].
  Color surface(LattePalette palette) => vacation ? palette.vacationSurface : palette.foam;
}

/// Calendar label used by both the daily and the weekly notebook.
class AgendaHolidayBadge extends StatelessWidget {
  /// Creates the annotation for [holiday].
  const AgendaHolidayBadge({super.key, required this.holiday, this.compact = false});

  /// Description including both occasions when a public holiday falls during a school break.
  final AgendaHoliday holiday;

  /// Whether the label fits on one small line, as in a timetable heading.
  final bool compact;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: DecoratedBox(
      decoration: BoxDecoration(color: holiday.surface(context.palette), borderRadius: BorderRadius.circular(LatteRadius.xs)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LatteSpace.sm, vertical: 2),
        child: Text(
          holiday.label,
          maxLines: compact ? 1 : null,
          overflow: compact ? TextOverflow.ellipsis : null,
          style: TextStyle(fontSize: compact ? 10.5 : 13, fontWeight: LatteWeight.semibold, color: holiday.ink(context.palette)),
        ),
      ),
    ),
  );
}

/// Height of one hour in the weekly timetable.
const double _hourHeight = 60;

/// Width of the hour labels on the left of the timetable.
const double _axisWidth = 40;

/// Narrowest day column, below which the timetable scrolls sideways.
const double _minimumColumnWidth = 112;

/// The week as a timetable, like the web notebook: one column per day and one row per hour.
///
/// The columns scroll sideways on a phone and open on the chosen day. Overlapping entries share their column.
class WeekAgenda extends StatefulWidget {
  /// Creates the week view.
  const WeekAgenda({
    super.key,
    required this.days,
    required this.selected,
    required this.holidayFor,
    required this.entries,
    required this.onDay,
    required this.onEdit,
    this.onActions,
  });

  /// Dates shown after applying the weekly display preference.
  final List<DateTime> days;

  /// Day the timetable scrolls to, marked by the caramel bookmark.
  final DateTime selected;

  /// Calendar annotations for a date, including overlapping school and public holidays.
  final AgendaHoliday Function(DateTime) holidayFor;

  /// Entries to place in the week.
  final List<Entry> entries;

  /// Called with a day whose heading is pressed.
  final ValueChanged<DateTime> onDay;

  /// Called with an entry to open.
  final ValueChanged<Entry> onEdit;

  /// Opens the journal actions for a long-pressed lesson.
  final ValueChanged<Entry>? onActions;

  /// Shares the vertical position only with the pinned headings. Horizontal scroll stays native.
  Widget asSliver() => SliverLayoutBuilder(
    builder: (_, constraints) => SliverToBoxAdapter(
      child: _HeaderOffset(offset: constraints.scrollOffset, child: this),
    ),
  );

  @override
  State<WeekAgenda> createState() => _WeekAgendaState();
}

class _WeekAgendaState extends State<WeekAgenda> {
  /// Sideways position of the day columns.
  final ScrollController columns = ScrollController();

  /// Width of a day column at the last layout.
  double columnWidth = _minimumColumnWidth;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => showSelectedDay());
  }

  @override
  void didUpdateWidget(WeekAgenda oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameDay(oldWidget.selected, widget.selected) || oldWidget.days.length != widget.days.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => showSelectedDay());
    }
  }

  @override
  void dispose() {
    columns.dispose();
    super.dispose();
  }

  /// Reveal the selected day without cropping the first date, including at the end of the week.
  void showSelectedDay() {
    if (!mounted || !columns.hasClients) {
      return;
    }
    final int index = widget.days.indexWhere((day) => DateUtils.isSameDay(day, widget.selected));
    if (index < 0) {
      return;
    }
    final ScrollPosition position = columns.position;
    final int visible = (position.viewportDimension / columnWidth).round();
    final double offset = (index - visible ~/ 2) * columnWidth;
    columns.jumpTo(offset.clamp(0, position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    final LattePalette palette = context.palette;
    final List<List<TimetableSlot>> slots = [for (final DateTime day in widget.days) layoutTimetableDay(widget.entries, day)];
    final Iterable<TimetableSlot> all = slots.expand((day) => day);
    // Office hours stay visible; earlier or later entries widen the range.
    final int first = all.fold(8 * 60, (earliest, slot) => min(earliest, slot.start)) ~/ 60;
    final int last = (all.fold(18 * 60, (latest, slot) => max(latest, slot.end)) / 60).ceil();
    final List<AgendaHoliday> holidays = [for (final DateTime day in widget.days) widget.holidayFor(day)];
    // Headings grow with the text size chosen on the phone.
    final double textScale = max(1.0, MediaQuery.textScalerOf(context).scale(14) / 14);
    final double axis = _axisWidth * textScale;
    final double hour = _hourHeight * textScale;
    final double headHeight = (holidays.any((holiday) => holiday.label.isNotEmpty) ? 78 : 56) * textScale;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.page,
        border: Border.all(color: palette.line),
        borderRadius: BorderRadius.circular(LatteRadius.lg),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(LatteRadius.lg - 1),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Size the grid to a whole number of days, even after a rotation or font change.
            final double available = constraints.maxWidth - axis;
            final int visible = (available / (_minimumColumnWidth * textScale)).floor().clamp(1, widget.days.length);
            final double width = available / visible;
            if (width != columnWidth) {
              columnWidth = width;
              WidgetsBinding.instance.addPostFrameCallback((_) => showSelectedDay());
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HourAxis(first: first, last: last, headHeight: headHeight, width: axis, hour: hour),
                Expanded(
                  child: Semantics(
                    label: translations.agenda.weekTimetable,
                    container: true,
                    child: SingleChildScrollView(
                      controller: columns,
                      physics: _DayScrollPhysics(width: () => columnWidth),
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (index, day) in widget.days.indexed)
                            _DayColumn(
                              day: day,
                              width: columnWidth,
                              hour: hour,
                              headHeight: headHeight,
                              first: first,
                              last: last,
                              selected: DateUtils.isSameDay(day, widget.selected),
                              holiday: holidays[index],
                              slots: slots[index],
                              onDay: () => widget.onDay(day),
                              onEdit: widget.onEdit,
                              onActions: widget.onActions,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Settle horizontal swipes on a full date even when several days fit side by side.
class _DayScrollPhysics extends PageScrollPhysics {
  /// Reads the current day width when the gesture ends, including after a rotation.
  const _DayScrollPhysics({required this.width, super.parent});

  /// The scroll position can outlive the layout that created it.
  final ValueGetter<double> width;

  @override
  _DayScrollPhysics applyTo(ScrollPhysics? ancestor) => _DayScrollPhysics(width: width, parent: buildParent(ancestor));

  // Treat one column as a page while retaining the actual scroll bounds.
  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) => super.createBallisticSimulation(position.copyWith(viewportDimension: width()), velocity);
}

/// Offset of the timetable within the surrounding vertical agenda.
class _HeaderOffset extends InheritedWidget {
  const _HeaderOffset({required this.offset, required super.child});

  /// Amount of the timetable already scrolled above the viewport.
  final double offset;

  @override
  bool updateShouldNotify(_HeaderOffset oldWidget) => offset != oldWidget.offset;
}

/// A day heading and its track share the same horizontal scroll and hit testing.
class _PinnedTrack extends StatelessWidget {
  const _PinnedTrack({required this.header, required this.headHeight, required this.body});

  /// Column heading.
  final Widget header;

  /// Height reserved for the heading when fully visible.
  final double headHeight;

  /// Hours or periods below the heading.
  final Widget body;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      Padding(
        padding: EdgeInsets.only(top: headHeight),
        child: body,
      ),
      Positioned(left: 0, right: 0, top: context.dependOnInheritedWidgetOfExactType<_HeaderOffset>()?.offset ?? 0, height: headHeight, child: header),
    ],
  );
}

/// The hour labels beside the day columns, which stay in place while the days scroll.
class _HourAxis extends StatelessWidget {
  const _HourAxis({required this.first, required this.last, required this.headHeight, required this.width, required this.hour});

  /// Scaled axis width.
  final double width;

  /// Height per hour, including the text size preference.
  final double hour;

  /// First hour shown.
  final int first;

  /// Hour where the timetable ends.
  final int last;

  /// Height of the day headings, left empty above the hours.
  final double headHeight;

  @override
  Widget build(BuildContext context) {
    final LattePalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: palette.line)),
      ),
      child: SizedBox(
        width: width,
        child: _PinnedTrack(
          headHeight: headHeight,
          header: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.page,
              border: Border(bottom: BorderSide(color: palette.line)),
            ),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int label = first; label < last; label++)
                SizedBox(
                  height: hour,
                  child: Padding(
                    padding: const EdgeInsets.only(top: LatteSpace.xs),
                    child: Text(
                      '$label h',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: LatteTextSize.xs, color: palette.muted, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One day of the timetable: its heading, then its entries placed along the hours.
class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.day,
    required this.width,
    required this.hour,
    required this.headHeight,
    required this.first,
    required this.last,
    required this.selected,
    required this.holiday,
    required this.slots,
    required this.onDay,
    required this.onEdit,
    this.onActions,
  });

  /// Date of the column.
  final DateTime day;

  /// Scaled height per hour.
  final double hour;

  /// Column width.
  final double width;

  /// Height of the heading.
  final double headHeight;

  /// First hour shown.
  final int first;

  /// Hour where the timetable ends.
  final int last;

  /// Whether this is the chosen day.
  final bool selected;

  /// School and public holidays of the day.
  final AgendaHoliday holiday;

  /// Entries of the day, placed by [layoutTimetableDay].
  final List<TimetableSlot> slots;

  /// Opens the day in the daily agenda.
  final VoidCallback onDay;

  /// Opens an entry.
  final ValueChanged<Entry> onEdit;

  /// Opens the journal actions for a long-pressed lesson.
  final ValueChanged<Entry>? onActions;

  @override
  Widget build(BuildContext context) {
    final LattePalette palette = context.palette;
    final DateTime now = clock.now();
    final bool today = DateUtils.isSameDay(day, now);
    final double time = now.hour + now.minute / 60;
    final Color track = holiday.vacation
        ? palette.vacationSurface
        : holiday.label.isNotEmpty
        ? Color.alphaBlend(palette.caramel.withValues(alpha: 0.16), palette.page)
        : selected
        ? palette.paper
        : palette.page;
    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: palette.line)),
        ),
        child: _PinnedTrack(
          headHeight: headHeight,
          header: FTappable(
            semanticsLabel: [capitalized(DateFormat('EEEE d MMMM', 'fr_FR').format(day)), if (holiday.label.isNotEmpty) holiday.label].join(' — '),
            onPress: onDay,
            child: Container(
              height: headHeight,
              decoration: BoxDecoration(
                color: selected ? palette.foam : palette.page,
                border: Border(
                  bottom: selected ? BorderSide(color: palette.espresso, width: 2) : BorderSide(color: palette.line),
                ),
              ),
              clipBehavior: Clip.hardEdge,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (selected)
                    const Positioned(
                      top: 0,
                      right: 10,
                      child: ExcludeSemantics(child: Bookmark(width: 11, height: 26)),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(LatteSpace.md, LatteSpace.sm, LatteSpace.xxl, LatteSpace.sm),
                    child: ExcludeSemantics(
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        maxHeight: double.infinity,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              capitalized(DateFormat('EEE', 'fr_FR').format(day).replaceAll('.', '')),
                              style: TextStyle(fontSize: LatteTextSize.xs, color: palette.muted),
                            ),
                            Text(
                              '${day.day}',
                              style: display.copyWith(fontSize: LatteTextSize.title, height: 1, color: today ? palette.crema : palette.espresso),
                            ),
                            if (holiday.label.isNotEmpty) ...[
                              const SizedBox(height: LatteSpace.xs),
                              AgendaHolidayBadge(holiday: holiday, compact: true),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: SizedBox(
            height: (last - first) * hour,
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                children: [
                  Column(
                    children: [
                      for (int label = first; label < last; label++)
                        Container(
                          height: hour,
                          decoration: BoxDecoration(
                            color: track,
                            border: Border(bottom: BorderSide(color: palette.line)),
                          ),
                        ),
                    ],
                  ),
                  for (final TimetableSlot slot in slots)
                    Positioned(
                      top: (slot.start / 60 - first) * hour,
                      height: (slot.end - slot.start) / 60 * hour,
                      left: slot.lane * constraints.maxWidth / slot.lanes,
                      width: constraints.maxWidth / slot.lanes,
                      child: _Period(entry: slot.entry, onPress: () => onEdit(slot.entry), onLongPress: onActions != null && slot.entry.kind == 'lesson' ? () => onActions!(slot.entry) : null),
                    ),
                  if (today && time >= first && time < last)
                    Positioned(
                      top: (time - first) * hour - 3,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: Row(
                          key: const ValueKey('agenda-now'),
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(color: palette.crema, shape: BoxShape.circle),
                              child: const SizedBox.square(dimension: 6),
                            ),
                            Expanded(child: Container(height: 1, color: palette.crema.withValues(alpha: .65))),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An entry in the timetable: its status, title, hours, class and room, as far as its height allows.
class _Period extends StatelessWidget {
  const _Period({required this.entry, required this.onPress, this.onLongPress});

  /// Entry shown.
  final Entry entry;

  /// Opens the entry.
  final VoidCallback onPress;

  /// Opens the actions available for this lesson.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final LattePalette palette = context.palette;
    // Councils and personal events share the dark look of the web timetable.
    final bool event = entry.kind == 'meeting' || entry.kind == 'council';
    final bool cancelled = entry.data['sourceStatus'] == 'cancelled';
    final Color text = event ? palette.foam : palette.espresso;
    final DateTime? start = entry.start;
    final DateTime? end = DateTime.tryParse(entry.data['end'] as String? ?? '')?.toLocal();
    final String hours = [
      if (start != null) DateFormat.Hm('fr_FR').format(start),
      if (end != null) DateFormat.Hm('fr_FR').format(end),
    ].join(' – ');
    final String place = [
      if (entry.data['group'] case final String group when group.isNotEmpty) group,
      if (entry.data['location'] case final String room when room.isNotEmpty) room,
    ].join(' · ');
    final String? notice = entry.timetableNotice;
    final bool filled = hasLessonContent(entry.data);
    final TextStyle small = TextStyle(fontSize: LatteTextSize.xs, height: notice == null ? 1.2 : 1, color: text);
    return FTappable(
      semanticsLabel: [
        ?notice,
        if (entry.hidden) translations.agenda.hiddenLesson,
        entry.timetableTitle,
        hours,
        place,
        if (filled) translations.agenda.filled,
      ].where((part) => part.isNotEmpty).join(' · '),
      onPress: onPress,
      onLongPress: onLongPress,
      onSecondaryPress: onLongPress,
      child: Container(
        margin: const EdgeInsets.all(1.5),
        padding: EdgeInsets.symmetric(horizontal: LatteSpace.xs, vertical: notice == null ? 3 : 1),
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          color: cancelled ? palette.foam : (event ? palette.espresso : palette.latte),
          borderRadius: BorderRadius.circular(LatteRadius.sm),
          border: Border(left: BorderSide(color: event ? palette.caramel : palette.roast, width: 3)),
        ),
        child: Stack(
          // The container clips the corner to its rounded edge.
          clipBehavior: Clip.none,
          children: [
            ExcludeSemantics(
              child: LayoutBuilder(
                builder: (context, box) {
                  // Measure the full range in the user's font. A partial time can be misleading.
                  final TextPainter metrics = TextPainter(
                    text: TextSpan(text: hours, style: DefaultTextStyle.of(context).style.merge(small)),
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                    maxLines: 1,
                  )..layout();
                  final int capacity = box.maxHeight ~/ metrics.height;
                  final bool showHours = metrics.width <= box.maxWidth;
                  metrics.dispose();

                  final bool lesson = entry.kind == 'lesson';
                  final String group = (entry.data['group'] as String? ?? '').trim();
                  final TextStyle bold = small.copyWith(fontWeight: LatteWeight.bold);
                  final List<(String, TextStyle)> lines = [
                    if (notice != null) (notice, bold),
                    if (lesson && place.isNotEmpty && (notice == null || capacity > 2)) (group.isNotEmpty && !showHours ? group : place, bold),
                    (entry.timetableTitle, cancelled ? bold.copyWith(decoration: TextDecoration.lineThrough) : bold),
                    if (showHours && hours.isNotEmpty) (hours, small),
                    if (entry.hidden) (translations.agenda.hiddenLesson, small),
                    if (!lesson && place.isNotEmpty) (place, small),
                  ];
                  return Column(
                    crossAxisAlignment: .start,
                    children: [
                      for (final (label, style) in lines.take(capacity)) Text(label, maxLines: 1, overflow: .ellipsis, style: style),
                    ],
                  );
                },
              ),
            ),
            // A folded corner, like the dog-ear of a page already written on. It takes no room from the text.
            if (filled)
              Positioned(
                top: -3,
                right: -4,
                child: CustomPaint(size: const Size.square(7), painter: _FoldedCorner(palette.caramel)),
              ),
          ],
        ),
      ),
    );
  }
}

/// The triangle of a folded corner, at the top right of a lesson with content.
class _FoldedCorner extends CustomPainter {
  _FoldedCorner(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_FoldedCorner old) => old.color != color;
}
