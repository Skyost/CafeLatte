part of 'home_page.dart';

/// The week's days, as the strip of day cards on the web agenda.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.day,
    required this.monday,
    required this.showDays,
    required this.hasEvent,
    required this.holidayFor,
    required this.onSelect,
    required this.onShift,
    required this.onPick,
  });
  final DateTime day;
  final DateTime monday;
  final bool showDays;
  final bool Function(DateTime) hasEvent;

  /// Calendar markings for each tappable day.
  final AgendaHoliday Function(DateTime) holidayFor;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onShift;
  final VoidCallback onPick;

  @override
  // The week sits on the notebook's leather cover; a caramel bookmark hangs from the chosen day.
  Widget build(BuildContext context) => PaperPanel(
    color: context.palette.chrome,
    border: context.palette.chromeRaised,
    padding: const EdgeInsets.fromLTRB(6, 6, 6, 10),
    child: Column(
      children: [
        Row(
          children: [
            IconAction(
              icon: FLucideIcons.chevronLeft,
              label: translations.home.previousWeek,
              color: context.palette.onChrome,
              onPress: () => onShift(-7),
            ),
            Expanded(
              child: FTappable(
                semanticsLabel: translations.common.goToDate,
                onPress: onPick,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    capitalized(DateFormat('MMMM y', 'fr_FR').format(day)),
                    textAlign: TextAlign.center,
                    style: display.copyWith(fontSize: 20, color: context.palette.onChrome),
                  ),
                ),
              ),
            ),
            IconAction(
              icon: FLucideIcons.chevronRight,
              label: translations.home.nextWeek,
              color: context.palette.onChrome,
              onPress: () => onShift(7),
            ),
          ],
        ),
        if (showDays)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final d = DateTime(
                        monday.year,
                        monday.month,
                        monday.day + i,
                      );
                      final bool selected = DateUtils.isSameDay(d, day);
                      final bool today = DateUtils.isSameDay(d, DateTime.now());
                      final AgendaHoliday holiday = holidayFor(d);
                      final bool marked = holiday.label.isNotEmpty;
                      final Color? holidayInk = marked ? holiday.ink(LattePalette.light) : null;
                      final Color color = holidayInk ?? (selected ? context.palette.caramel : context.palette.onChrome);
                      final Color? todaySurface = today && !selected ? const Color(0x1ff6efe6) : null;
                      return FTappable(
                        selected: selected,
                        semanticsLabel: [DateFormat.yMMMMEEEEd('fr_FR').format(d), if (marked) holiday.label].join(' — '),
                        onPress: () => onSelect(d),
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.bottomCenter,
                          children: [
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              decoration: BoxDecoration(
                                color: marked ? holiday.surface(LattePalette.light) : todaySurface,
                                border: marked && today && !selected ? Border.all(color: holiday.ink(LattePalette.light)) : null,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    capitalized(
                                      DateFormat(
                                        'EEE',
                                        'fr_FR',
                                      ).format(d).replaceAll('.', ''),
                                    ),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: holidayInk ?? (selected ? context.palette.caramel : context.palette.onChromeMuted),
                                    ),
                                  ),
                                  Text(
                                    '${d.day}',
                                    style: display.copyWith(
                                      fontSize: 21,
                                      color: color,
                                    ),
                                  ),
                                  Container(
                                    width: 4,
                                    height: 4,
                                    margin: const EdgeInsets.only(top: 2),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: hasEvent(d) ? color : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (selected)
                              const Positioned(
                                bottom: -18,
                                child: ExcludeSemantics(child: Bookmark()),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
      ],
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.text,
  });
  final IconData icon;
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => PaperPanel(
    padding: const EdgeInsets.all(22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: context.palette.roast, size: 26),
        const SizedBox(height: 12),
        Text(title, style: display.copyWith(fontSize: 22)),
        const SizedBox(height: 6),
        Text(text, style: TextStyle(color: context.palette.muted)),
      ],
    ),
  );
}

/// Notices about the notebook, PRONOTE and reminders, with a way to resolve them.
class _NoticeBanner extends ConsumerWidget {
  /// Creates the banner, counting [notes] entries in conflict.
  const _NoticeBanner({required this.notes});

  /// Entries whose two versions must be compared.
  final int notes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? notice = ref.watch(workspaceProvider.select((w) => w.notice));
    final JournalStatus journal = ref.watch(journalStatusProvider);
    final String? reminderWarning = ref.watch(reminderSchedulerProvider.select((r) => r.warning));
    if (notes == 0 && notice == null && reminderWarning == null && journal.notice == null && journal.conflicts.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: FAlert(
        icon: const Icon(FLucideIcons.info),
        title: Text(
          [
                ?notice,
                ?journal.notice,
                ?reminderWarning,
                if (notes == 1) translations.home.oneConflict else if (notes > 1) translations.home.conflicts(notes: notes),
              ].firstOrNull ??
              translations.home.journalDiffers,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (journal.conflicts.isNotEmpty) const JournalConflictLink(),
            if (notes > 0 || notice != null || reminderWarning != null)
              FButton(
                variant: FButtonVariant.ghost,
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                onPress: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const AccountPage()),
                ),
                suffix: const Icon(FLucideIcons.chevronRight),
                child: Text(translations.home.openNotebook),
              ),
          ],
        ),
      ),
    );
  }
}

/// A header action with a tooltip naming it.
class _HeaderAction extends StatelessWidget {
  /// Creates an action showing [icon].
  const _HeaderAction({required this.icon, required this.label, required this.onPress});

  /// Icon of the action.
  final IconData icon;

  /// Spoken label, also shown in the tooltip.
  final String label;

  /// Called when the action is pressed; null disables it.
  final VoidCallback? onPress;

  @override
  Widget build(BuildContext context) => FTooltip(
    tipBuilder: (context, _) => Text(label),
    child: FHeaderAction(
      icon: Icon(icon),
      semanticsLabel: label,
      onPress: onPress,
    ),
  );
}

/// The title of the day or week shown, with its number of entries and a way back to today.
class _DayHeading extends StatelessWidget {
  /// Creates the heading.
  const _DayHeading({required this.title, required this.count, required this.onToday});

  /// Day, week or history title.
  final String title;

  /// Number of entries shown, or null when it is not displayed.
  final String? count;

  /// Goes back to today, or null when today is shown.
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: display.copyWith(fontSize: 24, color: context.palette.espresso)),
            if (count case final String count) Text(count, style: TextStyle(color: context.palette.muted)),
          ],
        ),
      ),
      if (onToday != null)
        FButton(
          variant: FButtonVariant.outline,
          size: FButtonSizeVariant.sm,
          mainAxisSize: MainAxisSize.min,
          onPress: onToday,
          child: Text(translations.common.today),
        ),
    ],
  );
}

/// The tasks, then the notes, each under its own title.
class _NotesAndTasks extends StatelessWidget {
  /// Creates the lists of [entries].
  const _NotesAndTasks({required this.entries, required this.details, required this.onEdit, required this.onToggle});

  /// Tasks and notes to show.
  final List<Entry> entries;

  /// Line shown under the title of an entry.
  final String Function(Entry) details;

  /// Opens an entry.
  final ValueChanged<Entry> onEdit;

  /// Marks a task as done or to do.
  final ValueChanged<Entry> onToggle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (kind, label, icon) in [
        ('task', translations.home.tasks, FLucideIcons.squareCheckBig),
        ('note', translations.common.notes, FLucideIcons.stickyNote),
      ])
        if (entries.where((e) => e.kind == kind).toList() case final list when list.isNotEmpty) ...[
          CardTitle(text: label, icon: icon),
          const SizedBox(height: 10),
          FTileGroup(
            children: [
              for (final e in list)
                FTile(
                  onPress: () => onEdit(e),
                  prefix: kind == 'task'
                      ? FCheckbox(
                          semanticsLabel: e.data['done'] == true ? translations.home.markTodo : translations.home.markDone,
                          value: e.data['done'] == true,
                          onChange: (_) => onToggle(e),
                        )
                      : const Icon(FLucideIcons.fileText),
                  title: Text(
                    e.title,
                    style: TextStyle(
                      decoration: e.data['done'] == true ? TextDecoration.lineThrough : null,
                      color: e.data['done'] == true ? context.palette.muted : null,
                    ),
                  ),
                  subtitle: details(e).isEmpty
                      ? null
                      : Text(
                          details(e),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                  suffix: const Icon(FLucideIcons.chevronRight),
                ),
            ],
          ),
          const SizedBox(height: 22),
        ],
    ],
  );
}

/// The scrolling body of the home page: the links list, or the content of the other tabs.
class _HomeBody extends StatelessWidget {
  /// Creates the body.
  const _HomeBody({required this.showLinks, required this.bookmarks, required this.children});

  /// Whether the links tab is shown.
  final bool showLinks;

  /// Key of the links list, used by the add button.
  final GlobalKey<BookmarkListState> bookmarks;

  /// Content of the other tabs.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => showLinks
      ? SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 96),
          child: BookmarkList(key: bookmarks),
        )
      : ListView(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 96),
          children: children,
        );
}
