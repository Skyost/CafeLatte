part of 'entry_editor.dart';

/// Repetition of a new lesson or event over the following weeks, skipping school holidays on request.
mixin _RepeatSchedule on ConsumerState<EntryEditor> {
  /// Start of the first occurrence.
  DateTime get start;

  /// Kind of the edited entry.
  String get kind;

  /// Weeks between two repeated occurrences of a new lesson or event. 0 creates one entry.
  int repeatEvery = 0;

  /// Last day an occurrence can start.
  late DateTime repeatUntil = defaultRepeatEnd(start);

  /// Whether occurrences falling in school holidays are skipped.
  bool avoidHolidays = true;

  /// Holidays of the chosen zone, once loaded.
  List<SchoolHoliday> holidays = [];

  /// Loading of the holidays: idle, loading, ready or error.
  String holidayState = 'idle';

  /// Whether the entry is new and of a kind that can be repeated.
  bool get canRepeat => widget.entry == null && (kind == 'lesson' || kind == 'meeting');

  /// Starts of the following occurrences, holidays included.
  List<DateTime> get allRepeats => canRepeat ? repeatedStarts(start, repeatEvery, repeatUntil) : const [];

  /// Names of the holidays met by the following occurrences, once per occurrence.
  List<String> get clashes => [
    for (final date in allRepeats)
      if (holidayAt(date, holidays) case final SchoolHoliday h) h.name,
  ];

  /// Starts of the following occurrences that will be created.
  List<DateTime> get repeats => avoidHolidays && clashes.isNotEmpty
      ? repeatedStarts(
          start,
          repeatEvery,
          repeatUntil,
          skip: (date) => holidayAt(date, holidays) != null,
        )
      : allRepeats;

  /// Loads the holidays of [zone], or forgets them when no zone is chosen.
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

  /// Remembers the holiday zone and loads its calendar.
  void chooseHolidayZone(String? zone) {
    ref.read(holidayZoneProvider.notifier).choose(zone);
    loadHolidays(zone);
  }
}
