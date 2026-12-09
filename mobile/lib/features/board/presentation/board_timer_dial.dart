import 'dart:math' as math;

import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// A countdown with a pair of adjustment buttons aligned with each digit.
class BoardTimerDial extends StatelessWidget {
  /// Shows the remaining [seconds] and reports signed adjustments to the owning timer.
  const BoardTimerDial({super.key, required this.seconds, required this.onAdjust});

  /// Whole seconds left on the display.
  final int seconds;

  /// Adjusts the current run by the tapped digit's place value.
  final ValueChanged<int> onAdjust;

  @override
  Widget build(BuildContext context) {
    final List<String> groups = formatTimer(seconds).split(':');
    final int minutes = groups.length - 2;
    groups[minutes] = groups[minutes].padLeft(2, '0');
    final TextStyle style = display.copyWith(fontSize: LatteTextSize.boardClock, height: 1, color: LattePalette.light.ink, fontFeatures: const [FontFeature.tabularFigures()]);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: translations.board.timerRemaining,
      value: formatTimer(seconds),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, group) in groups.indexed) ...[
              if (index > 0) ExcludeSemantics(child: Text(':', style: style)),
              for (final (place, digit) in group.split('').indexed)
                _TimerDigit(
                  key: ValueKey((groups.length - index, group.length - place)),
                  digit: digit,
                  power: group.length - place - 1,
                  // Seconds, minutes and hours have units 1, 60 and 3600.
                  unit: groups.length - index - 1,
                  style: style,
                  canSubtract: seconds > 0,
                  onAdjust: onAdjust,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One decimal place with spoken labels identifying the amount being changed.
class _TimerDigit extends StatelessWidget {
  /// Creates the controls above and below [digit].
  const _TimerDigit({super.key, required this.digit, required this.power, required this.unit, required this.style, required this.canSubtract, required this.onAdjust});

  /// The numeral to display.
  final String digit;

  /// Decimal position counted from the right within the unit.
  final int power;

  /// Unit index, from seconds (0) to hours (2).
  final int unit;

  /// Typeface shared with the separator.
  final TextStyle style;

  /// Whether any time remains to remove.
  final bool canSubtract;

  /// Receives the change in seconds.
  final ValueChanged<int> onAdjust;

  @override
  Widget build(BuildContext context) {
    final int amount = math.pow(10, power).toInt();
    final int step = amount * [1, 60, 3600][unit];
    final String label = switch (unit) {
      0 => translations.board.timerSecondStep(n: amount),
      1 => translations.board.timerMinuteStep(n: amount),
      _ => translations.board.timerHourStep(n: amount),
    };
    return SizedBox(
      width: 44,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconAction(
            icon: FLucideIcons.plus,
            label: translations.board.timerAdd(amount: label),
            color: LattePalette.light.roast,
            onPress: () => onAdjust(step),
          ),
          ExcludeSemantics(child: Text(digit, style: style)),
          IconAction(
            icon: FLucideIcons.minus,
            label: translations.board.timerRemove(amount: label),
            color: LattePalette.light.roast,
            onPress: canSubtract ? () => onAdjust(-step) : null,
          ),
        ],
      ),
    );
  }
}
