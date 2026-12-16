part of 'entry_editor.dart';

/// Section heading and actions for transferring contents between agenda entries.
class _EventContentHeading extends StatelessWidget {
  /// Creates the toolbar for an editable or read-only destination.
  const _EventContentHeading({required this.label, required this.source, required this.writable, required this.notice, required this.onCopy, required this.onPaste, required this.onReplace});

  /// Heading of the journal or notes section.
  final String label;

  /// Title of the copied section, if it can be pasted here.
  final String? source;

  /// Whether the destination accepts pasted content.
  final bool writable;

  /// Last action announced inline, keeping the rest of the editor available.
  final String notice;

  /// Copies the open draft.
  final VoidCallback? onCopy;

  /// Appends to the open draft.
  final VoidCallback? onPaste;

  /// Replaces the journal contents in this draft.
  final VoidCallback? onReplace;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: LatteSpace.xl, bottom: LatteSpace.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              label,
              style: display.copyWith(fontSize: LatteTextSize.title, color: context.palette.espresso),
            ),
            Wrap(
              spacing: 2,
              children: [
                FButton(
                  variant: FButtonVariant.ghost,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  prefix: const Icon(FLucideIcons.clipboardCopy),
                  onPress: onCopy,
                  child: Text(translations.editor.copyAction),
                ),
                if (writable)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FTooltip(
                        tipBuilder: (context, _) => Text(switch (source) {
                          null => translations.editor.copyFirst,
                          '' => translations.editor.pasteContent,
                          final String title => translations.editor.pasteFrom(source: title),
                        }),
                        child: FButton(
                          variant: .ghost,
                          size: .sm,
                          mainAxisSize: MainAxisSize.min,
                          prefix: const Icon(FLucideIcons.clipboardPaste),
                          onPress: onPaste,
                          child: Text(translations.editor.pasteAction),
                        ),
                      ),
                      Container(width: 1, height: 16, color: context.palette.line),
                      FPopoverMenu.tiles(
                        menuAnchor: AlignmentDirectional.topEnd,
                        childAnchor: AlignmentDirectional.bottomEnd,
                        semanticsLabel: translations.editor.pasteOptions,
                        menuBuilder: (_, controller, _) => [
                          FTileGroup(
                            children: [
                              for (final (label, icon, action) in [
                                (translations.editor.pasteAppend, FLucideIcons.clipboardPaste, onPaste),
                                (translations.editor.pasteReplace, FLucideIcons.replace, onReplace),
                              ])
                                FTile(
                                  prefix: Icon(icon),
                                  title: Text(label),
                                  enabled: action != null,
                                  onPress: action == null
                                      ? null
                                      : () async {
                                          await controller.hide();
                                          if (context.mounted) {
                                            action();
                                          }
                                        },
                                ),
                            ],
                          ),
                        ],
                        builder: (_, controller, _) => IconAction(
                          label: translations.editor.pasteOptions,
                          icon: FLucideIcons.chevronDown,
                          onPress: onPaste == null ? null : controller.toggle,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
        if (notice.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: LatteSpace.xs),
              child: Text(
                notice,
                style: TextStyle(fontSize: LatteTextSize.sm, color: context.palette.muted),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The PRONOTE connection to renew before editing the journal, then its confirmation.
class _ReconnectNotice extends StatelessWidget {
  /// Creates the notice.
  const _ReconnectNotice({required this.restored, required this.onRenew});

  /// Whether the connection was renewed.
  final bool restored;

  /// Opens the teacher portal to renew the connection.
  final VoidCallback onRenew;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (restored)
        NotebookAlert(translations.common.reconnected, icon: FLucideIcons.circleCheck)
      else
        NotebookAlert(translations.editor.pronoteReconnectJournal, title: translations.common.pronoteReconnect, icon: FLucideIcons.triangleAlert),
      if (!restored) ...[
        const SizedBox(height: LatteSpace.sm),
        FButton(
          variant: FButtonVariant.outline,
          prefix: const Icon(FLucideIcons.rotateCw),
          onPress: onRenew,
          child: Text(translations.common.renewConnection),
        ),
      ],
      const SizedBox(height: LatteSpace.xl),
    ],
  );
}

/// A lesson read from the PRONOTE timetable, whose slot cannot be edited.
class _TimetableSummary extends StatelessWidget {
  /// Creates the summary of the lesson [title].
  const _TimetableSummary({
    required this.title,
    required this.start,
    required this.end,
    required this.group,
    required this.room,
  });

  /// Lesson name.
  final String title;

  /// Start of the slot, as displayed.
  final String start;

  /// End of the slot, as displayed.
  final String end;

  /// Class or group.
  final String group;

  /// Room.
  final String room;

  @override
  Widget build(BuildContext context) => PaperPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: display.copyWith(fontSize: LatteTextSize.title, color: context.palette.espresso),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Icon(FLucideIcons.lock, size: 14, color: context.palette.muted),
            const SizedBox(width: LatteSpace.sm),
            Flexible(
              child: Text(
                translations.editor.pronoteReadOnly,
                style: TextStyle(color: context.palette.muted, fontSize: LatteTextSize.sm),
              ),
            ),
          ],
        ),
        const SizedBox(height: LatteSpace.lg),
        Wrap(
          spacing: 28,
          runSpacing: 10,
          children: [
            for (final (label, value) in [
              (translations.editor.start, start),
              (translations.editor.end, end),
              (translations.editor.group, group),
              (translations.editor.room, room),
            ])
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(color: context.palette.muted, fontSize: LatteTextSize.sm),
                  ),
                  Text(value.isEmpty ? translations.common.notProvided : value),
                ],
              ),
          ],
        ),
      ],
    ),
  );
}

/// The checklist of things to prepare, with a field to add one.
class _TodoList extends StatelessWidget {
  /// Creates the checklist of [todos].
  const _TodoList({
    required this.todos,
    required this.input,
    required this.onToggle,
    required this.onRemove,
    required this.onAdd,
  });

  /// Things to prepare, in order.
  final List<Json> todos;

  /// Text of the next thing to add.
  final TextEditingController input;

  /// Called when a thing is checked or unchecked.
  final void Function(Json todo, bool done) onToggle;

  /// Removes a thing from the list.
  final ValueChanged<Json> onRemove;

  /// Adds the typed thing to the list.
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final todo in todos)
        Padding(
          padding: const EdgeInsets.only(bottom: LatteSpace.sm),
          child: Row(
            children: [
              Expanded(
                child: FCheckbox(
                  value: todo['done'] == true,
                  label: Text(todo['text'] as String),
                  onChange: (done) => onToggle(todo, done),
                ),
              ),
              IconAction(
                icon: FLucideIcons.x,
                label: translations.editor.removeTask,
                onPress: () => onRemove(todo),
              ),
            ],
          ),
        ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 8,
        children: [
          Expanded(
            child: FTextField(
              control: FTextFieldControl.managed(controller: input),
              hint: translations.editor.addTask,
              textCapitalization: TextCapitalization.sentences,
              onSubmit: (_) => onAdd(),
            ),
          ),
          FButton.icon(
            semanticsLabel: translations.editor.addThisTask,
            onPress: onAdd,
            child: const Icon(FLucideIcons.plus),
          ),
        ],
      ),
    ],
  );
}

/// Date, times, class and room of a dated entry.
class _ScheduleFields extends StatelessWidget {
  /// Creates the fields of an entry of [kind].
  const _ScheduleFields({
    required this.kind,
    required this.start,
    required this.end,
    required this.groups,
    required this.group,
    required this.location,
    required this.onStart,
    required this.onEnd,
  });

  /// Kind of the entry; a task only has a due date and time.
  final String kind;

  /// Start, or due date and time of a task.
  final DateTime start;

  /// End of an event.
  final DateTime end;

  /// Classes found in the notebook, offered as shortcuts.
  final List<String> groups;

  /// Class or group of the entry.
  final TextEditingController group;

  /// Room of the entry.
  final TextEditingController location;

  /// Called with the new start; the end moves with it.
  final ValueChanged<DateTime> onStart;

  /// Called with the new end.
  final ValueChanged<DateTime> onEnd;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FDateField.calendar(
        label: Text(kind == 'task' ? translations.editor.due : translations.editor.date),
        selectionControl: FDateSelectionControl.managedSingle(
          initial: DateTime.utc(start.year, start.month, start.day),
          onChange: (d) {
            if (d != null) {
              onStart(DateTime(d.year, d.month, d.day, start.hour, start.minute));
            }
          },
        ),
      ),
      const SizedBox(height: LatteSpace.lg),
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: FTimeField.picker(
              label: Text(kind == 'task' ? translations.editor.time : translations.editor.start),
              hour24: true,
              control: FTimeFieldControl.managed(
                initial: FTime(start.hour, start.minute),
                onChange: (t) {
                  if (t != null) {
                    onStart(DateTime(start.year, start.month, start.day, t.hour, t.minute));
                  }
                },
              ),
            ),
          ),
          if (kind != 'task')
            Expanded(
              // Rebuilt when the start moves, since the end follows it.
              child: FTimeField.picker(
                key: ValueKey(('end', start)),
                label: Text(translations.editor.end),
                hour24: true,
                control: FTimeFieldControl.managed(
                  initial: FTime(end.hour, end.minute),
                  onChange: (t) {
                    if (t != null) {
                      onEnd(DateTime(end.year, end.month, end.day, t.hour, t.minute));
                    }
                  },
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: LatteSpace.lg),
      if (kind != 'task') ...[
        _EditorField(controller: group, label: translations.editor.group, hint: translations.editor.groupHint),
        if (groups.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: LatteSpace.lg),
            child: ValueListenableBuilder(
              valueListenable: group,
              builder: (context, value, _) => Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final g in groups.take(12))
                    FButton(
                      variant: value.text == g ? FButtonVariant.secondary : FButtonVariant.outline,
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      onPress: () => group.text = g,
                      child: Text(g),
                    ),
                ],
              ),
            ),
          ),
        _EditorField(controller: location, label: translations.editor.room, hint: translations.editor.roomHint),
      ],
    ],
  );
}

/// The repetition of a lesson or an event, with the school holidays it skips or meets.
class _RepeatFields extends ConsumerWidget {
  /// Creates the repetition fields.
  const _RepeatFields({
    required this.kind,
    required this.every,
    required this.until,
    required this.occurrences,
    required this.clashes,
    required this.avoidHolidays,
    required this.holidayState,
    required this.onEvery,
    required this.onUntil,
    required this.onZone,
    required this.onAvoidHolidays,
  });

  /// Kind of the repeated entry.
  final String kind;

  /// Weeks between two occurrences, or 0 for a single one.
  final int every;

  /// Last day an occurrence can fall on.
  final DateTime until;

  /// Occurrences that will be created after the first one.
  final List<DateTime> occurrences;

  /// Names of the holidays met by the occurrences.
  final List<String> clashes;

  /// Whether the occurrences during holidays are skipped.
  final bool avoidHolidays;

  /// Loading state of the holiday calendar: `idle`, `loading`, `ready` or `error`.
  final String holidayState;

  /// Called with the chosen number of weeks between occurrences.
  final ValueChanged<int> onEvery;

  /// Called with the chosen last day.
  final ValueChanged<DateTime> onUntil;

  /// Called with the chosen holiday zone, or null to ignore holidays.
  final ValueChanged<String?> onZone;

  /// Called when skipping holidays is turned on or off.
  final ValueChanged<bool> onAvoidHolidays;

  /// The sentence describing what will be created.
  String summary(String? zone) {
    if (occurrences.isEmpty) {
      return kind == 'lesson' ? translations.editor.firstDateLesson : translations.editor.firstDateEvent;
    }
    final String names = clashes.toSet().join(', ');
    final String last = DateFormat('EEEE d MMMM', 'fr_FR').format(occurrences.last);
    final String series = kind == 'lesson' ? translations.editor.repeatLessons(count: occurrences.length + 1, date: last) : translations.editor.repeatEvents(count: occurrences.length + 1, date: last);
    final String holidays = clashes.isNotEmpty && avoidHolidays
        ? translations.editor.skippedWeeks(n: clashes.length, names: names)
        : clashes.isNotEmpty
        ? translations.editor.holidayClash(n: clashes.length, names: names)
        : holidayState == 'loading'
        ? translations.editor.readingHolidays
        : holidayState == 'error'
        ? translations.editor.holidaysUnavailable
        : zone == null
        ? translations.editor.holidayZoneHint
        : translations.editor.noHolidayClash;
    return series + holidays + translations.editor.repeatContentHint;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? zone = ref.watch(holidayZoneProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: LatteSpace.lg),
        FSelect<int>(
          label: Text(translations.editor.repeat),
          items: {
            translations.editor.repeatOnce: 0,
            translations.editor.repeatWeekly: 1,
            translations.editor.repeatEveryOtherWeek: 2,
          },
          control: FSelectControl.managed(
            initial: every,
            onChange: (v) => onEvery(v ?? 0),
          ),
        ),
        if (every > 0) ...[
          const SizedBox(height: LatteSpace.lg),
          FDateField.calendar(
            label: Text(translations.editor.repeatUntil),
            selectionControl: FDateSelectionControl.managedSingle(
              initial: DateTime.utc(until.year, until.month, until.day),
              onChange: (d) {
                if (d != null) {
                  onUntil(DateTime(d.year, d.month, d.day));
                }
              },
            ),
          ),
          const SizedBox(height: LatteSpace.lg),
          FSelect<String>(
            label: Text(translations.editor.holidays),
            items: {
              translations.editor.ignoreHolidays: '',
              for (final zone in holidayZones) zone: zone,
            },
            control: FSelectControl.managed(
              initial: zone ?? '',
              onChange: (value) => onZone(value == null || value.isEmpty ? null : value),
            ),
          ),
          if (clashes.isNotEmpty) ...[
            const SizedBox(height: LatteSpace.md),
            FCheckbox(
              label: Text(
                clashes.length > 1 ? translations.editor.skipHolidays(clashCount: clashes.length) : translations.editor.skipHoliday,
              ),
              value: avoidHolidays,
              onChange: onAvoidHolidays,
            ),
          ],
          const SizedBox(height: LatteSpace.md),
          NotebookAlert(summary(zone), icon: FLucideIcons.repeat, variant: clashes.isNotEmpty && !avoidHolidays ? FAlertVariant.destructive : FAlertVariant.primary),
        ],
      ],
    );
  }
}

/// The save button, and a link to the school's PRONOTE.
class _SaveActions extends StatelessWidget {
  /// Creates the actions.
  const _SaveActions({
    required this.enabled,
    required this.portal,
    required this.onSave,
    required this.onPublish,
  });

  /// Whether saving is possible now.
  final bool enabled;

  /// PRONOTE portal of the school, when it is a safe HTTPS address.
  final Uri? portal;

  /// Saves the entry.
  final VoidCallback onSave;

  /// Saves and publishes an editable PRONOTE lesson.
  final VoidCallback? onPublish;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FButton(
        onPress: enabled ? onSave : null,
        prefix: const Icon(FLucideIcons.check),
        child: Text(translations.common.save),
      ),
      if (onPublish != null) ...[
        const SizedBox(height: LatteSpace.sm),
        FButton(
          variant: .outline,
          prefix: const Icon(FLucideIcons.send),
          onPress: enabled ? onPublish : null,
          child: Text(translations.editor.saveAndPublish, textAlign: TextAlign.center),
        ),
      ],
      if (portal case final Uri portal) ...[
        const SizedBox(height: LatteSpace.xs),
        FTappable(
          semanticsLabel: translations.common.openPronote,
          onPress: () => launchUrl(portal, mode: LaunchMode.externalApplication),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: LatteSpace.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    translations.editor.pronoteHost(host: portal.host),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.palette.muted, fontSize: LatteTextSize.sm),
                  ),
                ),
                const SizedBox(width: LatteSpace.sm),
                Icon(FLucideIcons.externalLink, size: 14, color: context.palette.muted),
              ],
            ),
          ),
        ),
      ],
    ],
  );
}

/// Compact journal visibility control shared by all linked lesson drafts.
class _PublicationVisibility extends StatelessWidget {
  /// Creates the selector for a lesson starting at [start].
  const _PublicationVisibility({required this.value, required this.start, required this.onChanged});

  /// Current mode or an explicit ISO date.
  final String value;

  /// Suggested visibility day when scheduling the lesson.
  final DateTime start;

  /// Records a change without sending it to the provider.
  final ValueChanged<String> onChanged;

  /// Edits an existing date without resetting it when the picker is cancelled.
  Future<void> chooseDate(BuildContext context) async {
    final DateTime now = DateTime.now();
    final DateTime? day = await pickDate(context, parseDueDate(value) ?? (start.isAfter(now) ? start : now));
    if (day != null && context.mounted) {
      onChanged(DateFormat('yyyy-MM-dd').format(day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? day = parseDueDate(value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FSelect<String>(
          key: ValueKey(value),
          label: Text(translations.editor.journalVisibility),
          description: value == 'automatic' ? Text(translations.editor.visibilityHint) : null,
          items: {
            translations.editor.visibilityAutomatic: 'automatic',
            translations.editor.visibilityImmediate: 'immediate',
            translations.editor.visibilityScheduled: 'scheduled',
          },
          control: FSelectControl.managed(
            initial: day == null ? value : 'scheduled',
            onChange: (choice) {
              if (choice == 'scheduled') {
                final DateTime now = DateTime.now();
                onChanged(DateFormat('yyyy-MM-dd').format(start.isAfter(now) ? start : now));
              } else if (choice != null) {
                onChanged(choice);
              }
            },
          ),
        ),
        if (day != null) ...[
          const SizedBox(height: LatteSpace.sm),
          FButton(
            variant: FButtonVariant.outline,
            onPress: () => chooseDate(context),
            child: Text(translations.editor.visibilityDate(date: DateFormat('dd/MM/yyyy').format(day))),
          ),
        ],
      ],
    );
  }
}
