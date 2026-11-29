import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/board/domain/board_draw.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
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
DrawRound moduleRound(Json module) => drawRound(module['text'] as String? ?? '', (module['drawn'] as List? ?? []).cast<String>());

/// The current level or drawn entry shown in previews and projection.
String activityValue(Json module) {
  if (module['type'] == 'voice') {
    return voiceLabels[module['voice']] ?? translations.board.silent;
  }
  final DrawRound round = moduleRound(module);
  return round.selected.lastOrNull ?? (round.remaining.isEmpty ? translations.board.drawEmpty : translations.board.drawReady);
}

/// The controls and result of a voice or draw module during projection.
class BoardActivity extends StatelessWidget {
  /// Creates the activity for [module] and reports changes to its board.
  const BoardActivity({super.key, required this.module, required this.onChange});

  /// Editable settings of this module.
  final Json module;

  /// Applies a change to the current screen.
  final ValueChanged<Json> onChange;

  @override
  Widget build(BuildContext context) {
    final voice = module['type'] == 'voice';
    final DrawRound round = moduleRound(module);
    final bool complete = round.remaining.isEmpty && round.selected.isNotEmpty;
    return Column(
      spacing: 8,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            activityValue(module),
            textAlign: TextAlign.center,
            style: display.copyWith(fontSize: 34, color: LattePalette.light.ink),
          ),
        ),
        if (voice)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            children: [
              for (final level in voiceLabels.entries)
                Semantics(
                  selected: level.key == (module['voice'] ?? 'silent'),
                  child: FButton.icon(
                    size: FButtonSizeVariant.sm,
                    variant: level.key == (module['voice'] ?? 'silent') ? FButtonVariant.primary : FButtonVariant.secondary,
                    onPress: () => onChange({'voice': level.key}),
                    semanticsLabel: level.value,
                    child: Icon(_voiceIcons[level.key]),
                  ),
                ),
            ],
          )
        else ...[
          if (round.remaining.isNotEmpty || complete)
            Text(
              complete ? translations.board.roundDone : translations.board.drawProgress(drawn: round.selected.length, total: round.selected.length + round.remaining.length),
              style: TextStyle(color: LattePalette.light.muted),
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
      ],
    );
  }
}
