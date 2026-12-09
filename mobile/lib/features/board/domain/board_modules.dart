import 'dart:math';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';

/// Modules of a class screen, in the order the editor offers them.
const List<String> boardModuleTypes = ['clock', 'analog', 'timer', 'stopwatch', 'countdown', 'instruction', 'steps', 'lesson', 'qr', 'voice', 'draw', 'groups'];

/// A module of a class screen, kept in its stored form so that the editor can change it in place
/// and the web notebook reads the same fields. Typed getters cover the fields shared by every module.
extension type BoardModule(Json json) implements Json {
  /// Copies a stored module.
  BoardModule.from(Map<dynamic, dynamic> stored) : json = Json.from(stored);

  /// Stable identifier of the module within its screen.
  String get id => json['id'] as String;

  /// Kind of module, one of [boardModuleTypes].
  String get type => json['type'] as String;

  /// Free text of the module: instruction, steps, roster or link, depending on [type].
  String get text => json['text'] as String? ?? '';

  /// Saved rectangle in free placement, in thousandths of the board.
  Json? get frame => json['frame'] as Json?;

  /// Whether the clock shows seconds.
  bool get showSeconds => json['showSeconds'] == true;

  /// Whether the module starts a new row of the grid.
  bool get newRow => json['newRow'] == true;

  /// Number of grid columns the module spans.
  int get span => json['span'] as int? ?? 1;
}

/// Reads the starting duration of a timer, including older minute-only layouts.
int timerSeconds(BoardModule module) => (module['minutes'] as int? ?? 5) * 60 + (module['seconds'] as int? ?? 0);

/// Checks the two components of a starting duration between one second and four hours.
bool validTimerDuration(Object? minutes, Object? seconds) =>
    minutes is int && seconds is int && minutes >= 0 && seconds >= 0 && seconds < 60 && minutes * 60 + seconds >= 1 && minutes * 60 + seconds <= 14400;

/// Formats a timer or stopwatch as m:ss, or h:mm:ss from the first hour.
String formatTimer(int total) {
  final String seconds = (total % 60).toString().padLeft(2, '0');
  final int minutes = total ~/ 60;
  return minutes < 60 ? '$minutes:$seconds' : '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}:$seconds';
}

/// Distinct non-empty lines of a roster, keyed by their lower case spelling.
Map<String, String> rosterEntries(String roster) {
  final entries = <String, String>{};
  for (final String line in roster.split('\n')) {
    final String label = line.trim();
    if (label.isNotEmpty) {
      entries.putIfAbsent(label.toLowerCase(), () => label);
    }
  }
  return entries;
}

/// Shuffles the roster into balanced groups, by number of groups or by number of members.
List<List<String>> formGroups(BoardModule module, [Random? random]) {
  final List<String> entries = rosterEntries(module.text).values.toList()..shuffle(random);
  final int value = module['groupValue'] as int? ?? 2;
  final int count = min(entries.length, module['groupBy'] == 'size' ? (entries.length / value).ceil() : value);
  final List<List<String>> groups = [for (int i = 0; i < count; i++) <String>[]];
  for (final (int index, String entry) in entries.indexed) {
    groups[index % count].add(entry);
  }
  return groups;
}

/// Groups still matching the roster after an edit, with the spelling of the roster.
List<List<String>> currentGroups(BoardModule module) {
  final Map<String, String> entries = rosterEntries(module.text);
  return [
    for (final group in (module['groups'] as List? ?? []).whereType<List<dynamic>>())
      if ([for (final name in group.whereType<String>()) ?entries[name.toLowerCase()]] case final List<String> members when members.isNotEmpty) members,
  ];
}

/// Non-empty lines of a list of steps, with the step in progress kept within the list.
({List<String> steps, int current}) stepList(BoardModule module) {
  final List<String> steps = (module.text).split('\n').map((line) => line.trim()).where((line) => line.isNotEmpty).toList();
  return (steps: steps, current: (module['step'] as int? ?? 0).clamp(0, max(0, steps.length - 1)));
}

/// Parses a calendar day written as YYYY-MM-DD, or returns null when it is not a real day.
DateTime? parseDay(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    return null;
  }
  final [int year, int month, int day] = value.split('-').map(int.parse).toList();
  final date = DateTime(year, month, day);
  return date.year == year && date.month == month && date.day == day ? date : null;
}

/// Formats a local day as YYYY-MM-DD.
String formatDay(DateTime day) => '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

/// Whole days from the local day of [now] to [day], negative once the day has passed.
int daysUntil(DateTime day, DateTime now) => DateTime.utc(day.year, day.month, day.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

/// The lesson in progress, otherwise the next one of the day, skipping hidden and cancelled lessons.
({Entry entry, bool current})? lessonOfDay(List<Entry> entries, DateTime now) {
  final midnight = DateTime(now.year, now.month, now.day + 1);
  ({Entry entry, bool current, DateTime start})? best;
  for (final Entry entry in entries) {
    final DateTime? start = entry.start;
    if (entry.kind != 'lesson' || entry.deleted || entry.hidden || entry.data['sourceStatus'] == 'cancelled' || start == null) {
      continue;
    }
    final DateTime end = DateTime.tryParse(entry.data['end'] as String? ?? '')?.toLocal() ?? start.add(const Duration(hours: 1));
    final bool current = !start.isAfter(now) && now.isBefore(end);
    if (!current && (start.isBefore(now) || !start.isBefore(midnight))) {
      continue;
    }
    if (best == null || (current && !best.current) || (current == best.current && start.isBefore(best.start))) {
      best = (entry: entry, current: current, start: start);
    }
  }
  return best == null ? null : (entry: best.entry, current: best.current);
}
