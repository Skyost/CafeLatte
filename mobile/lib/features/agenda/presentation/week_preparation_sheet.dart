import 'package:cafe_latte/core/utils/text.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/features/agenda/domain/preparation.dart';
import 'package:cafe_latte/features/agenda/domain/week_days.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';

/// Opens the weekly checklist above the timetable, keeping the agenda's active filters.
Future<void> showWeekPreparation(BuildContext context, {required DateTime monday, required bool showHidden, required bool Function(Entry) matches}) => showFSheet<void>(
  context: context,
  side: FLayout.btt,
  mainAxisMaxRatio: .9,
  builder: (_) => _PreparationSheet(monday: monday, showHidden: showHidden, matches: matches),
);

/// The live notebook checklist, including changes synchronized while the sheet is open.
class _PreparationSheet extends ConsumerStatefulWidget {
  /// Creates the checklist for the visible week and filters.
  const _PreparationSheet({required this.monday, required this.showHidden, required this.matches});

  /// First local day of the week displayed in the agenda.
  final DateTime monday;

  /// Whether hidden entries count towards occupation of a weekend day.
  final bool showHidden;

  /// School and class filters selected before opening the sheet.
  final bool Function(Entry) matches;

  @override
  ConsumerState<_PreparationSheet> createState() => _PreparationSheetState();
}

class _PreparationSheetState extends ConsumerState<_PreparationSheet> {
  /// Today's week starts on Monday, including when tomorrow falls in the next week.
  bool get _currentWeek {
    final DateTime now = clock.now();
    return widget.monday == DateTime(now.year, now.month, now.day + 1 - now.weekday);
  }

  /// Start on the next visible day in the current week, or on the week being browsed.
  late bool _tomorrow = _currentWeek;

  /// Completed tasks stay out of the way until the teacher requests them.
  bool _showDone = false;

  /// Records a single change in SQLite, where the normal notebook sync can pick it up.
  void _check(PreparationTask task, bool done) {
    try {
      ref.read(workspaceProvider).setPreparationDone(task.entry.id, task.id, done: done);
    } catch (error) {
      feedback(context, message(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime now = clock.now();
    final Workspace workspace = ref.watch(workspaceProvider);
    final Iterable<Entry> entries = workspace.entries.where((entry) => widget.showHidden || !entry.hidden);
    final bool hideEmptyWeekends = workspace.store.hideEmptyWeekends;
    final DateTime next = nextAgendaDay(now, entries, hideEmptyWeekends: hideEmptyWeekends);
    final List<DateTime> days = _tomorrow ? [next] : weekDays(widget.monday, entries, hideEmptyWeekends: hideEmptyWeekends);
    final DateTime from = days.first;
    final DateTime last = days.last;
    final DateTime until = DateTime(last.year, last.month, last.day + 1);
    final Set<int> weekdays = days.map((day) => day.weekday).toSet();
    final List<PreparationTask> tasks = preparationsBetween(entries.where(widget.matches), from, until).where((task) => weekdays.contains(task.start.weekday)).toList();
    final int completed = tasks.where((task) => task.done).length;
    final List<PreparationTask> visible = _showDone ? tasks : tasks.where((task) => !task.done).toList();
    final DateFormat date = DateFormat('EEEE d MMMM', 'fr_FR');
    final String caption = _tomorrow ? capitalized(date.format(from)) : translations.home.weekOf(monday: DateFormat('d MMMM', 'fr_FR').format(from));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.page,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle(
                text: translations.editor.toPrepare,
                icon: FLucideIcons.clipboardCheck,
                trailing: IconAction(icon: FLucideIcons.x, label: translations.common.done, onPress: () => Navigator.pop(context)),
              ),
              const SizedBox(height: 8),
              Segmented<bool>(
                expand: true,
                wrapLabels: true,
                label: translations.agenda.preparationPeriod,
                values: {
                  true: next == DateTime(now.year, now.month, now.day + 1) ? translations.agenda.tomorrow : capitalized(DateFormat.EEEE('fr_FR').format(next)),
                  false: _currentWeek ? translations.agenda.thisWeek : translations.agenda.displayedWeek,
                },
                value: _tomorrow,
                onChanged: (value) => setState(() {
                  _tomorrow = value;
                  _showDone = false;
                }),
              ),
              const SizedBox(height: 14),
              if (visible.isEmpty) ...[
                ServiceHeading(text: caption, first: true),
                Text(completed > 0 ? translations.agenda.allPrepared : translations.agenda.nothingToPrepare, style: TextStyle(color: context.palette.muted)),
              ] else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: visible.length,
                    itemBuilder: (_, index) {
                      final PreparationTask task = visible[index];
                      final String group = task.entry.data['group'] as String? ?? '';
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (index == 0 || task.start.weekday != visible[index - 1].start.weekday) ServiceHeading(text: capitalized(date.format(task.start)), first: index == 0),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 52),
                            child: FCheckbox(
                              label: Text(task.text, style: TextStyle(decoration: task.done ? TextDecoration.lineThrough : null)),
                              description: Text('${group.isEmpty ? task.entry.title : group} · ${DateFormat.Hm('fr_FR').format(task.start)}'),
                              value: task.done,
                              onChange: (done) => _check(task, done),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              if (completed > 0)
                Semantics(
                  expanded: _showDone,
                  child: FButton(
                    variant: FButtonVariant.ghost,
                    prefix: Icon(_showDone ? FLucideIcons.chevronUp : FLucideIcons.chevronDown),
                    onPress: () => setState(() => _showDone = !_showDone),
                    child: Flexible(child: Text(translations.agenda.completedTasks(count: completed))),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
