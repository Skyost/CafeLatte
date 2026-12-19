part of 'home_page.dart';

/// Prefer a single picker over three stacked buttons at large text sizes.
class _AgendaRange extends StatelessWidget {
  /// Selects the current agenda view, adapting to the available label width.
  const _AgendaRange({required this.value, required this.onChanged});

  /// Active agenda view.
  final String value;

  /// Switches the view for both compact and regular controls.
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final Map<String, String> choices = {
      'day': translations.common.day,
      'week': translations.common.week,
      'history': translations.home.history,
    };
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < context.textWidth(234) + 8) {
          return Semantics(
            label: translations.common.agendaView,
            child: FSelect<String>(
              key: ValueKey(value),
              items: {for (final entry in choices.entries) entry.value: entry.key},
              control: FSelectControl.managed(
                initial: value,
                onChange: (choice) {
                  if (choice != null) {
                    onChanged(choice);
                  }
                },
              ),
            ),
          );
        }
        return Segmented<String>(
          expand: true,
          wrapLabels: true,
          fitLabels: true,
          label: translations.common.agendaView,
          values: choices,
          value: value,
          onChanged: onChanged,
        );
      },
    );
  }
}

/// Distinguish an up-to-date notebook from the last successful transfer.
class _SyncSummary extends StatelessWidget {
  /// Summarizes the last transfer alongside any edits still awaiting upload.
  const _SyncSummary({required this.now, required this.lastSync, required this.pending, required this.current});

  /// Local date for deciding whether the time alone is sufficient.
  final DateTime now;

  /// Last successful sync for this account, if any.
  final DateTime? lastSync;

  /// Local edits not yet confirmed by the server.
  final int pending;

  /// Whether the last attempt succeeded without outstanding conflicts.
  final bool current;

  @override
  Widget build(BuildContext context) {
    final List<String> lines = [];
    if (pending > 0) {
      lines.add(translations.account.pendingChanges(n: pending));
    }
    if (lastSync case final DateTime last) {
      final String time = DateFormat.Hm('fr_FR').format(last);
      final bool upToDate = current && pending == 0;
      if (DateUtils.isSameDay(now, last)) {
        lines.add(upToDate ? translations.agenda.lastSynced(time: time) : translations.agenda.lastSuccess(time: time));
      } else {
        final String date = DateFormat.yMd('fr_FR').format(last);
        lines.add(upToDate ? translations.agenda.lastSyncedOn(date: date, time: time) : translations.agenda.lastSuccessOn(date: date, time: time));
      }
    }
    return lines.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: LatteSpace.xs),
            child: Text(
              lines.join('\n'),
              style: TextStyle(color: context.palette.muted, fontSize: LatteTextSize.xs),
            ),
          );
  }
}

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
    padding: const EdgeInsets.fromLTRB(LatteSpace.sm, LatteSpace.sm, LatteSpace.sm, LatteSpace.md),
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
                  padding: const EdgeInsets.symmetric(vertical: LatteSpace.sm),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final bool short = box.maxWidth < context.textWidth(164);
                      final String date = showDays ? capitalized(DateFormat(short ? 'MMM y' : 'MMMM y', 'fr_FR').format(day)) : DateFormat('d MMM y', 'fr_FR').format(monday);
                      return FittedBox(
                        fit: .scaleDown,
                        child: Text(
                          showDays || short ? date : translations.home.weekOf(monday: date),
                          style: display.copyWith(fontSize: LatteTextSize.title, color: context.palette.onChrome),
                        ),
                      );
                    },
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
          LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final DateTime d = DateTime(
                          monday.year,
                          monday.month,
                          monday.day + i,
                        );
                        final bool selected = DateUtils.isSameDay(d, day);
                        final bool today = DateUtils.isSameDay(d, clock.now());
                        final AgendaHoliday holiday = holidayFor(d);
                        final bool marked = holiday.label.isNotEmpty;
                        // The cover is dark in both themes, and so are its holidays: the chosen day keeps its caramel ink.
                        final Color? holidayInk = holiday.vacation ? holiday.ink(LattePalette.dark) : null;
                        final Color holidaySurface = holiday.vacation ? holiday.surface(LattePalette.dark) : context.palette.chromeRaised;
                        final Color color = selected ? context.palette.caramel : holidayInk ?? context.palette.onChrome;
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
                                // The stack would otherwise shrink the surface to the width of its text.
                                width: double.infinity,
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                padding: const EdgeInsets.symmetric(vertical: LatteSpace.sm),
                                decoration: BoxDecoration(
                                  color: marked ? holidaySurface : todaySurface,
                                  border: marked && (selected || today) ? Border.all(color: color) : null,
                                  borderRadius: BorderRadius.circular(LatteRadius.md),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      capitalized(
                                        DateFormat(
                                          box.maxWidth / 7 < context.textWidth(30) ? 'EEEEE' : 'EEE',
                                          'fr_FR',
                                        ).format(d).replaceAll('.', ''),
                                      ),
                                      style: TextStyle(
                                        fontSize: LatteTextSize.xs,
                                        color: selected ? context.palette.caramel : holidayInk ?? context.palette.onChromeMuted,
                                      ),
                                    ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '${d.day}',
                                        // Keep adjacent two-digit dates separated at large text sizes.
                                        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: box.maxWidth / (7 * 30)),
                                        style: display.copyWith(
                                          fontSize: LatteTextSize.title,
                                          color: color,
                                        ),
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
          ),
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
    final bool recoverable = ref.watch(workspaceProvider.select((w) => w.hasAnnualCopies));
    if (!recoverable && notes == 0 && notice == null && reminderWarning == null && journal.notice == null && journal.conflicts.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: LatteSpace.lg),
      child: FTileGroup(
        children: [
          if (journal.conflicts.isNotEmpty) const JournalConflictLink(),
          if (recoverable)
            NavigationTile(
              icon: FLucideIcons.archive,
              title: translations.backup.annualCopies,
              onPress: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SynchronisationPage())),
            ),
          if (notes > 0 || notice != null || journal.notice != null)
            NavigationTile(
              icon: FLucideIcons.refreshCw,
              title: notes == 0
                  ? translations.account.synchronisation
                  : notes == 1
                  ? translations.home.oneConflict
                  : translations.home.conflicts(notes: notes),
              subtitle: notice == null && journal.notice == null ? null : [?notice, ?journal.notice].join('\n'),
              onPress: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SynchronisationPage())),
            ),
          if (reminderWarning != null)
            NavigationTile(
              icon: FLucideIcons.bell,
              title: translations.account.reminders,
              subtitle: reminderWarning,
              onPress: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ReminderSettingsPage())),
            ),
        ],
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
  const _DayHeading({required this.title, required this.shortTitle, required this.count, required this.onToday});

  /// Day, week or history title.
  final String title;

  /// Date without the month already visible in the week strip.
  final String shortTitle;

  /// Number of entries shown for this date.
  final String count;

  /// Goes back to today, or null when today is shown.
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < context.textWidth(216)) {
        return Semantics(
          label: count,
          child: CardTitle(
            text: shortTitle,
            trailing: onToday == null ? null : IconAction(icon: FLucideIcons.calendarCheck, label: translations.common.today, onPress: onToday),
          ),
        );
      }
      final Widget heading = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(text: title),
          Text(count, style: TextStyle(color: context.palette.muted)),
        ],
      );
      if (onToday == null) {
        return heading;
      }
      final Widget today = FButton(
        variant: FButtonVariant.outline,
        size: FButtonSizeVariant.sm,
        mainAxisSize: MainAxisSize.min,
        onPress: onToday,
        child: Text(translations.common.today),
      );
      return box.maxWidth < context.textWidth(295)
          ? Column(crossAxisAlignment: .start, spacing: LatteSpace.sm, children: [heading, today])
          : Row(
              crossAxisAlignment: .end,
              spacing: LatteSpace.sm,
              children: [
                Expanded(child: heading),
                today,
              ],
            );
    },
  );
}

/// The tasks, then the notes, each under its own title.
class _NotesAndTasks extends StatelessWidget {
  /// Creates the lists of [entries].
  const _NotesAndTasks({required this.entries, required this.details, required this.selectedId, required this.onEdit, required this.onToggle});

  /// Tasks and notes to show.
  final List<Entry> entries;

  /// Entry shown alongside this list on wide layouts.
  final String? selectedId;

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
      for (final (kind, label) in [('task', translations.home.tasks), ('note', translations.common.notes)])
        if (entries.where((e) => e.kind == kind).toList() case final list when list.isNotEmpty) ...[
          ServiceHeading(text: label, first: kind == 'task' || entries.every((e) => e.kind != 'task')),
          FTileGroup(
            children: [
              for (final e in list)
                FTile(
                  selected: e.id == selectedId,
                  // The 48 px hit target already includes the space around the checkbox.
                  style: kind == 'task' ? const .delta(contentStyle: .delta(suffixedPadding: .value(EdgeInsetsDirectional.fromSTEB(1, 7, 13, 7)), prefixIconSpacing: 2)) : const .context(),
                  onPress: () => onEdit(e),
                  prefix: kind == 'task'
                      ? FTappable(
                          semanticsButton: false,
                          semanticsChecked: e.data['done'] == true,
                          semanticsLabel: '${e.data['done'] == true ? translations.home.markTodo : translations.home.markDone} · ${e.title}',
                          onPress: () => onToggle(e),
                          child: SizedBox.square(
                            dimension: 48,
                            child: Center(
                              child: ExcludeSemantics(
                                child: ExcludeFocus(
                                  child: IgnorePointer(child: FCheckbox(value: e.data['done'] == true)),
                                ),
                              ),
                            ),
                          ),
                        )
                      : const Icon(FLucideIcons.stickyNote),
                  title: Text(
                    e.title,
                    maxLines: 3,
                    softWrap: true,
                    overflow: TextOverflow.ellipsis,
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
                  suffix: Icon(e.id == selectedId ? FLucideIcons.bookOpen : FLucideIcons.chevronRight),
                ),
            ],
          ),
        ],
    ],
  );
}

/// The scrolling body of the home page: the links list, or the content of the other tabs.
class _HomeBody extends StatelessWidget {
  /// Creates the body.
  const _HomeBody({required this.showLinks, required this.bookmarks, required this.agenda, required this.children});

  /// The agenda has a header action, so it needs no room for a floating button.
  final bool agenda;

  /// Whether the links tab is shown.
  final bool showLinks;

  /// Key of the links list, used by the add button.
  final GlobalKey<BookmarkListState> bookmarks;

  /// Content of the other tabs.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => showLinks
      ? SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(0, LatteSpace.xs, 0, 96),
          child: BookmarkList(key: bookmarks),
        )
      : CustomScrollView(
          key: ValueKey(agenda),
          physics: agenda ? const AlwaysScrollableScrollPhysics() : null,
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: LatteSpace.xs)),
            for (final child in children)
              if (child is WeekAgenda) child.asSliver() else SliverToBoxAdapter(child: child),
            SliverToBoxAdapter(child: SizedBox(height: agenda ? LatteSpace.md : 96)),
          ],
        );
}

/// Swiping the daily agenda moves by one calendar day, even across a weekend.
class _SwipeDay extends StatefulWidget {
  const _SwipeDay({required this.onShift, required this.child});

  /// Called with one day in either direction.
  final ValueChanged<int> onShift;

  /// Scrollable day list, including its date selector.
  final Widget child;

  @override
  State<_SwipeDay> createState() => _SwipeDayState();
}

class _SwipeDayState extends State<_SwipeDay> {
  /// Only horizontal drags past the threshold change the day.
  double distance = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    excludeFromSemantics: true,
    onHorizontalDragStart: (_) => distance = 0,
    onHorizontalDragUpdate: (details) => distance += details.delta.dx,
    onHorizontalDragEnd: (details) {
      if (distance.abs() >= 48 || (details.primaryVelocity ?? 0).abs() >= 350) {
        widget.onShift(distance < 0 ? 1 : -1);
      }
    },
    child: widget.child,
  );
}

/// One chronological section of the weekly list, including holidays and empty days.
class _WeekDayList extends StatelessWidget {
  const _WeekDayList({required this.date, required this.holiday, required this.onDay, required this.rows});

  /// Date opened by the heading.
  final DateTime date;

  /// School and public holiday annotations.
  final AgendaHoliday holiday;

  /// Switch to the corresponding daily view.
  final VoidCallback onDay;

  /// Schedule ordered by start time.
  final List<AgendaTile> rows;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: LatteSpace.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FTappable(
          onPress: onDay,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: CardTitle(text: capitalized(DateFormat('EEEE d MMMM', 'fr_FR').format(date)), trailing: const Icon(FLucideIcons.chevronRight, size: 18)),
          ),
        ),
        if (holiday.label.isNotEmpty) AgendaHolidayBadge(holiday: holiday),
        if (rows.isEmpty) Text(translations.agenda.noEventSentence, style: TextStyle(color: context.palette.muted)) else FTileGroup(children: rows),
      ],
    ),
  );
}
