import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/core/utils/text.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';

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
    this.showDate = false,
    this.showSchool = false,
  });

  /// Entry shown in the row.
  final Entry entry;

  /// Opens the entry.
  final VoidCallback onPress;

  /// Whether the date precedes the details, for lists that span several days.
  final bool showDate;

  /// Whether the school is part of the details, when the notebook spans several schools.
  final bool showSchool;

  @override
  Widget build(BuildContext context) {
    final DateTime? start = entry.start;
    final String details = [
      if (showDate && start != null) DateFormat('d MMM y', 'fr_FR').format(start),
      entry.agendaKind,
      if (entry.timetableNotice case final String notice) notice,
      if (showSchool && entry.data['schoolPortal'] is String) Uri.parse(entry.data['schoolPortal'] as String).host,
      if (entry.data['group'] case final String group when group.isNotEmpty) group,
      if (entry.data['location'] case final String room when room.isNotEmpty) room,
    ].join(' · ');
    final List<String> extra = [
      if (entry.hidden) translations.agenda.hiddenLesson,
      if (entry.data['lessonTitle'] case final String title when title.isNotEmpty) title,
    ];
    final String content = entry.kind == 'lesson' ? lessonBody(entry.data).trim() : '';
    final List<Json> work = entry.kind == 'lesson' && (entry.data['homework'] ?? '') != '' ? courseAssignments(entry.data) : const <Json>[];
    return FTile(
      onPress: onPress,
      // A fixed column keeps titles aligned whatever the hour.
      prefix: SizedBox(
        width: 52,
        child: start == null
            ? null
            : Text(
                DateFormat.Hm('fr_FR').format(start),
                softWrap: false,
                style: const TextStyle(
                  color: espresso,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
      title: Text(
        entry.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: entry.data['sourceStatus'] == 'cancelled' ? const TextStyle(decoration: TextDecoration.lineThrough) : null,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text([details, ...extra].join('\n')),
          if (content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: ink),
              ),
            ),
          for (final task in work)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                task['due'] == null ? translations.agenda.todo(text: task['text'] as Object) : translations.agenda.todoDue(text: task['text'] as Object, due: task['due'] as Object),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: espresso,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      suffix: const Icon(FLucideIcons.chevronRight),
    );
  }
}

/// Visible calendar description and whether its date falls within the chosen school vacation zone.
typedef AgendaHoliday = ({String label, bool vacation});

/// The same pair of colors identifies each holiday in the agenda and its day selector.
extension AgendaHolidayColors on AgendaHoliday {
  /// Text and marker color against [surface].
  Color get ink => vacation ? vacationMark : roast;

  /// Surface behind a calendar annotation.
  Color get surface => vacation ? vacationSurface : foam;
}

/// Calendar label used by both the daily and the weekly notebook.
class AgendaHolidayBadge extends StatelessWidget {
  /// Creates the annotation for [holiday].
  const AgendaHolidayBadge({super.key, required this.holiday});

  /// Description including both occasions when a public holiday falls during a school break.
  final AgendaHoliday holiday;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: DecoratedBox(
      decoration: BoxDecoration(color: holiday.surface, borderRadius: BorderRadius.circular(4)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          holiday.label,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: holiday.ink),
        ),
      ),
    ),
  );
}

/// The week's entries, grouped by day.
class WeekAgenda extends StatelessWidget {
  /// Creates the week view.
  const WeekAgenda({
    super.key,
    required this.days,
    required this.holidayFor,
    required this.entries,
    required this.onDay,
    required this.onEdit,
  });

  /// Dates shown after applying the weekly display preference.
  final List<DateTime> days;

  /// Calendar annotations for a date, including overlapping school and public holidays.
  final AgendaHoliday Function(DateTime) holidayFor;

  /// Entries to place in the week.
  final List<Entry> entries;

  /// Called with a day whose heading is pressed.
  final ValueChanged<DateTime> onDay;

  /// Called with an entry to open.
  final ValueChanged<Entry> onEdit;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: days.map((day) {
      final List<Entry> lessons = entries.where((e) => occursOn(e, day)).toList();
      final AgendaHoliday holiday = holidayFor(day);
      return FTileGroup(
        children: [
          FTile(
            onPress: () => onDay(day),
            title: Text(
              capitalized(DateFormat('EEEE d MMMM', 'fr_FR').format(day)),
              style: display.copyWith(fontSize: 20, color: espresso),
            ),
            subtitle: holiday.label.isNotEmpty
                ? AgendaHolidayBadge(holiday: holiday)
                : lessons.isEmpty
                ? Text(translations.agenda.noEvent)
                : null,
            suffix: const Icon(FLucideIcons.chevronRight),
          ),
          for (final entry in lessons) AgendaTile(entry: entry, onPress: () => onEdit(entry)),
        ],
      );
    }).toList(),
  );
}
