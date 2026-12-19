import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/board/domain/board_draw.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/board/presentation/board_contents.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Voice choices shared by the editor and the projected board.
Map<String, String> get voiceLabels => {
  'silent': translations.board.silent,
  'whisper': translations.board.whisper,
  'discussion': translations.board.discussion,
};

const Map<String, IconData> _voiceIcons = {
  'silent': FLucideIcons.volumeX,
  'whisper': FLucideIcons.messageCircle,
  'discussion': FLucideIcons.messagesSquare,
};

/// The round stored on a draw module.
DrawRound moduleRound(BoardModule module) => drawRound(module.text, (module['drawn'] as List? ?? []).cast<String>());

/// Number of names in the roster of a draw or groups module, as a sentence.
String rosterSize(BoardModule module) {
  final int count = rosterEntries(module.text).length;
  return count == 0
      ? translations.board.drawEmpty
      : count == 1
      ? translations.board.rosterOne
      : translations.board.rosterCount(count: count);
}

/// A short summary of a module, shown in the editor's previews and list.
String activityValue(BoardModule module) {
  switch (module.type) {
    case 'voice':
      return voiceLabels[module['voice']] ?? translations.board.silent;
    case 'draw':
      final DrawRound round = moduleRound(module);
      return round.selected.lastOrNull ?? (round.remaining.isEmpty ? translations.board.drawEmpty : translations.board.drawReady);
    case 'steps':
      final ({List<String> steps, int current}) plan = stepList(module);
      return plan.steps.isEmpty ? translations.board.noSteps : plan.steps[plan.current];
    case 'groups':
      final int count = currentGroups(module).length;
      return count == 0 ? rosterSize(module) : translations.board.groupTotal(count: count);
    case 'countdown':
      final DateTime? day = parseDay(module['date']);
      final int days = day == null ? 0 : daysUntil(day, clock.now());
      return day == null
          ? ''
          : days > 0
          ? translations.board.dayTotal(count: days)
          : countdownText(module, clock.now())!.value;
    case 'qr':
      return module['text'] as String? ?? Uri.tryParse(module['url'] as String? ?? '')?.host ?? '';
    case 'stopwatch':
      return '0:00';
    case 'lesson':
      return translations.board.lessonHint;
  }
  return module.text;
}

/// The controls and result of an activity module during projection: voice level, draw, groups or steps.
class BoardActivity extends StatelessWidget {
  /// Creates the activity for [module] and reports changes to its board.
  const BoardActivity({super.key, required this.module, required this.onChange});

  /// Editable settings of this module.
  final BoardModule module;

  /// Applies a change to the current screen.
  final ValueChanged<Json> onChange;

  @override
  Widget build(BuildContext context) {
    final TextStyle muted = TextStyle(color: LattePalette.light.muted);
    switch (module.type) {
      case 'voice':
        final String voice = module['voice'] as String? ?? 'silent';
        return Column(
          spacing: LatteSpace.sm,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                activityValue(module),
                textAlign: TextAlign.center,
                style: display.copyWith(fontSize: LatteTextSize.boardValue, color: LattePalette.light.ink),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: LatteSpace.xs,
              children: [
                for (final level in voiceLabels.entries)
                  Semantics(
                    selected: level.key == voice,
                    child: FButton.icon(
                      size: FButtonSizeVariant.sm,
                      variant: level.key == voice ? FButtonVariant.primary : FButtonVariant.secondary,
                      onPress: () => onChange({'voice': level.key}),
                      semanticsLabel: level.value,
                      child: Icon(_voiceIcons[level.key]),
                    ),
                  ),
              ],
            ),
          ],
        );
      case 'groups':
        final List<List<String>> groups = currentGroups(module);
        return Column(
          spacing: LatteSpace.sm,
          children: [
            if (groups.isEmpty)
              Text(rosterSize(module), style: muted)
            else
              Semantics(
                liveRegion: true,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: LatteSpace.sm,
                  runSpacing: LatteSpace.sm,
                  children: [
                    for (final (int index, List<String> group) in groups.indexed)
                      Container(
                        constraints: const BoxConstraints(minWidth: 110, maxWidth: 200),
                        padding: const EdgeInsets.symmetric(horizontal: LatteSpace.md, vertical: LatteSpace.sm),
                        decoration: BoxDecoration(
                          color: LattePalette.light.page.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(LatteRadius.sm),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              translations.board.groupName(number: index + 1),
                              style: TextStyle(fontSize: LatteTextSize.xs, fontWeight: LatteWeight.semibold, color: LattePalette.light.roast),
                            ),
                            Text(group.join(', '), style: TextStyle(color: LattePalette.light.ink)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: FButton(
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.secondary,
                prefix: const Icon(FLucideIcons.shuffle),
                onPress: rosterEntries(module.text).length < 2 ? null : () => onChange({'groups': formGroups(module)}),
                child: Text(groups.isEmpty ? translations.board.formGroups : translations.board.newGroups),
              ),
            ),
          ],
        );
      case 'steps':
        return BoardSteps(module: module, onChange: onChange);
    }
    final DrawRound round = moduleRound(module);
    final bool complete = round.remaining.isEmpty && round.selected.isNotEmpty;
    return Column(
      spacing: LatteSpace.sm,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            activityValue(module),
            textAlign: TextAlign.center,
            style: display.copyWith(fontSize: LatteTextSize.boardValue, color: LattePalette.light.ink),
          ),
        ),
        if (round.remaining.isNotEmpty || complete)
          Text(
            complete ? translations.board.roundDone : translations.board.drawProgress(drawn: round.selected.length, total: round.selected.length + round.remaining.length),
            style: muted,
          ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: FButton(
            size: FButtonSizeVariant.sm,
            mainAxisSize: MainAxisSize.min,
            variant: FButtonVariant.secondary,
            prefix: Icon(complete ? FLucideIcons.rotateCcw : FLucideIcons.shuffle),
            onPress: round.remaining.isEmpty && !complete ? null : () => onChange({'drawn': complete ? <String>[] : drawNext(round)}),
            child: Text(complete ? translations.board.restartRound : translations.board.drawAction),
          ),
        ),
      ],
    );
  }
}

/// Full sequence or current step, with the same navigation and progress in both layouts.
class BoardSteps extends StatelessWidget {
  /// With [onExpand], show the active step and open the full sequence on tap.
  const BoardSteps({super.key, required this.module, required this.onChange, this.onExpand});

  /// Stored steps and current position.
  final BoardModule module;

  /// Applies a new step to the projected module.
  final ValueChanged<Json> onChange;

  /// Opens the full list from the active step in a compact card.
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    final (:List<String> steps, :int current) = stepList(module);
    final TextStyle muted = TextStyle(color: LattePalette.light.muted);
    if (steps.isEmpty) {
      return FittedBox(
        fit: .scaleDown,
        child: Text(translations.board.noSteps, style: muted),
      );
    }
    final String progress = translations.board.stepProgress(current: current + 1, total: steps.length);
    return LayoutBuilder(
      builder: (context, box) {
        final bool narrow = box.maxWidth < 238;
        final Widget navigation = Row(
          mainAxisAlignment: .center,
          children: [
            FButton.icon(
              variant: .secondary,
              semanticsLabel: translations.board.previousStep,
              onPress: current == 0 ? null : () => onChange({'step': current - 1}),
              child: const Icon(FLucideIcons.chevronLeft),
            ),
            Flexible(
              child: Semantics(
                liveRegion: true,
                label: progress,
                excludeSemantics: true,
                child: Padding(
                  padding: const .symmetric(horizontal: LatteSpace.sm),
                  child: FittedBox(
                    fit: .scaleDown,
                    child: Text(narrow ? '${current + 1} / ${steps.length}' : progress, style: muted),
                  ),
                ),
              ),
            ),
            FButton.icon(
              variant: .secondary,
              semanticsLabel: translations.board.nextStep,
              onPress: current == steps.length - 1 ? null : () => onChange({'step': current + 1}),
              child: const Icon(FLucideIcons.chevronRight),
            ),
          ],
        );
        final Widget active = FTappable(
          onPress: onExpand,
          child: Center(
            heightFactor: 1,
            child: FittedBox(
              fit: .scaleDown,
              child: Text(
                steps[current],
                style: display.copyWith(fontSize: narrow ? LatteTextSize.body : LatteTextSize.title, color: LattePalette.light.ink),
              ),
            ),
          ),
        );
        return Column(
          mainAxisSize: .min,
          mainAxisAlignment: .center,
          spacing: LatteSpace.xs,
          children: [
            if (onExpand == null)
              for (final (int index, String step) in steps.indexed) _StepRow(number: index + 1, text: step, done: index < current, current: index == current)
            else if (box.hasBoundedHeight)
              Flexible(child: active)
            else
              active,
            if (steps.length > 1) navigation,
          ],
        );
      },
    );
  }
}

/// One step of the list, numbered, checked once done and highlighted while in progress.
class _StepRow extends StatelessWidget {
  const _StepRow({required this.number, required this.text, required this.done, required this.current});

  final int number;
  final String text;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    const LattePalette colors = LattePalette.light;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: LatteSpace.sm, vertical: LatteSpace.xs),
      decoration: BoxDecoration(
        color: current ? colors.page : null,
        borderRadius: BorderRadius.circular(LatteRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: LatteSpace.sm,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: current
                  ? colors.roast
                  : done
                  ? colors.latte
                  : colors.page,
              border: Border.all(color: current || done ? const Color(0x00000000) : colors.controlBorder),
            ),
            child: done
                ? Icon(FLucideIcons.check, size: 13, color: colors.roast, semanticLabel: translations.board.stepDone)
                : Text(
                    '$number',
                    style: TextStyle(fontSize: LatteTextSize.xs, fontWeight: LatteWeight.semibold, color: current ? colors.page : colors.roast),
                  ),
          ),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontWeight: current ? LatteWeight.semibold : LatteWeight.regular,
                color: done ? colors.muted : colors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
