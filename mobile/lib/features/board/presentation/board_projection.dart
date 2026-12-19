import 'dart:async';
import 'dart:math' as math;

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/board/presentation/board_activities.dart';
import 'package:cafe_latte/features/board/presentation/board_analog_clock.dart';
import 'package:cafe_latte/features/board/presentation/board_background.dart';
import 'package:cafe_latte/features/board/presentation/board_canvas.dart';
import 'package:cafe_latte/features/board/presentation/board_contents.dart';
import 'package:cafe_latte/features/board/presentation/board_lesson.dart';
import 'package:cafe_latte/features/board/presentation/board_page.dart';
import 'package:cafe_latte/features/board/presentation/board_timer_dial.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';

/// Full-screen view of a class screen, with live clocks and timers.
class BoardProjection extends StatefulWidget {
  /// Shows [modules] over the background of [layout].
  const BoardProjection({super.key, required this.title, required this.modules, required this.layout, required this.origin});

  /// Name of the projected screen.
  final String title;

  /// Modules in reading order.
  final List<BoardModule> modules;

  /// Appearance and arrangement of the screen.
  final BoardLayout layout;

  /// Origin of the synchronization server, used to load daily images.
  final String origin;
  @override
  State<BoardProjection> createState() => _BoardProjectionState();
}

/// Runs the timers of the projected modules.
class _BoardProjectionState extends State<BoardProjection> {
  /// Redraws the clock and running timers every second.
  late final Timer ticker;
  final running = <String, DateTime>{};
  final remaining = <String, int>{};

  /// Start of running stopwatches, shifted back by the time already measured.
  final watchSince = <String, DateTime>{};

  /// Time measured by paused stopwatches.
  final watchElapsed = <String, Duration>{};
  @override
  void initState() {
    super.initState();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    ticker.cancel();
    super.dispose();
  }

  int seconds(BoardModule m) {
    if (m.type == 'stopwatch') {
      final DateTime? since = watchSince[m.id];
      return (since == null ? (watchElapsed[m.id] ?? Duration.zero) : clock.now().difference(since)).inSeconds;
    }
    final DateTime? end = running[m.id];
    if (end == null) {
      return remaining[m.id] ?? timerSeconds(m);
    }
    final Duration left = end.difference(clock.now());
    return left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil();
  }

  @override
  Widget build(BuildContext context) => FScaffold(
    childPad: false,
    scaffoldStyle: const .delta(backgroundColor: boardGreen),
    header: FHeader.nested(
      title: Text(widget.title, style: TextStyle(color: LattePalette.light.page)),
      style: .delta(
        titleTextStyle: .delta(color: LattePalette.light.page),
        actionStyle: .delta(
          iconStyle: .delta([.all(.delta(color: LattePalette.light.page))]),
        ),
      ),
      prefixes: [
        FHeaderAction.back(
          semanticsLabel: translations.common.back,
          onPress: () => Navigator.maybePop(context),
        ),
      ],
    ),
    child: BoardBackground(
      source: widget.layout.background,
      fit: widget.layout.backgroundFit,
      origin: widget.origin,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final Widget canvas = BoardCanvas(
              columns: widget.layout.columns,
              modules: widget.modules,
              free: widget.layout.free,
              builder: (module) => _ProjectedModule(
                cardOpacity: widget.layout.cardOpacity,
                showModuleTitles: widget.layout.showModuleTitles,
                module: module,
                seconds: seconds(module),
                running: (running[module.id]?.isAfter(clock.now()) ?? false) || watchSince.containsKey(module.id),
                onToggle: () => toggle(module),
                onAdjust: (delta) => adjust(module, delta),
                onReset: () => reset(module),
                onChange: (patch) => setState(() => module.addAll(patch)),
              ),
            );
            return widget.layout.free
                ? Padding(
                    padding: const EdgeInsets.all(LatteSpace.lg),
                    // Same proportions as the editor, with bands on other screens.
                    child: Center(
                      child: AspectRatio(aspectRatio: 16 / 9, child: canvas),
                    ),
                  )
                : ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                    child: SingleChildScrollView(padding: const EdgeInsets.all(LatteSpace.lg), child: canvas),
                  );
          },
        ),
      ),
    ),
  );

  /// Starts or pauses the timer of module [m].
  void toggle(BoardModule m) => setState(() {
    final String id = m.id;
    if (m.type == 'stopwatch') {
      if (watchSince.remove(id) case final DateTime since) {
        watchElapsed[id] = clock.now().difference(since);
      } else {
        watchSince[id] = clock.now().subtract(watchElapsed[id] ?? Duration.zero);
      }
      return;
    }
    if (running.containsKey(id)) {
      remaining[id] = seconds(m);
      running.remove(id);
    } else {
      running[id] = clock.now().add(Duration(seconds: seconds(m)));
    }
  });

  /// Shifts the live deadline or paused balance, stopping cleanly at zero.
  void adjust(BoardModule module, int delta) => setState(() {
    final String id = module.id;
    final DateTime? end = running[id];
    final DateTime now = clock.now();
    if (end != null && end.isAfter(now)) {
      final DateTime adjusted = end.add(Duration(seconds: delta));
      if (adjusted.isAfter(now)) {
        running[id] = adjusted;
        return;
      }
    }
    final int balance = seconds(module) + delta;
    remaining[id] = balance > 0 ? balance : 0;
    running.remove(id);
  });

  /// Puts the timer of module [m] back to its full duration.
  void reset(BoardModule m) => setState(() {
    running.remove(m.id);
    remaining.remove(m.id);
    watchSince.remove(m.id);
    watchElapsed.remove(m.id);
  });
}

/// One projected module with a tinted surface shared with the editor.
class _ProjectedModule extends StatelessWidget {
  /// Creates the card of [module].
  const _ProjectedModule({
    required this.module,
    required this.seconds,
    required this.cardOpacity,
    required this.showModuleTitles,
    required this.running,
    required this.onToggle,
    required this.onAdjust,
    required this.onReset,
    required this.onChange,
  });

  /// Module settings.
  final BoardModule module;

  /// Seconds left on a timer, or measured by a stopwatch.
  final int seconds;

  /// Percentage of the card surface that covers the background.
  final int cardOpacity;

  /// Includes the visual heading above each module.
  final bool showModuleTitles;

  /// Whether the timer is running.
  final bool running;

  /// Starts or pauses the timer.
  final VoidCallback onToggle;

  /// Adds or removes time from this run independently of the configured duration.
  final ValueChanged<int> onAdjust;

  /// Puts the timer back to its full duration.
  final VoidCallback onReset;

  /// Updates the active voice level or draw round.
  final ValueChanged<Json> onChange;

  @override
  Widget build(BuildContext context) {
    final bool timer = module.type == 'timer' || module.type == 'stopwatch';
    final Color text = LattePalette.light.ink;
    final Widget card = Container(
      padding: const EdgeInsets.all(LatteSpace.sm),
      decoration: BoxDecoration(
        color: modulePaper(module.type, cardOpacity),
        borderRadius: BorderRadius.circular(LatteRadius.lg),
        border: Border.all(color: const Color(0x22ffffff)),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final Widget content = FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: box.maxWidth.clamp(220.0, double.infinity),
              child: Column(
                children: [
                  if (showModuleTitles) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          moduleIcons[module.type] ?? FLucideIcons.layoutGrid,
                          size: 16,
                          color: chalkAccent,
                        ),
                        const SizedBox(width: LatteSpace.sm),
                        Flexible(
                          child: Text(
                            moduleNames[module.type] ?? translations.board.module,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: LattePalette.light.muted),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: LatteSpace.md),
                  ],
                  if (module.type == 'clock') ...[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        clockTime(module),
                        style: display.copyWith(fontSize: LatteTextSize.boardClock, color: text, fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ),
                    Text(
                      DateFormat('EEEE d MMMM', 'fr_FR').format(clock.now()),
                      style: TextStyle(color: text),
                    ),
                  ],
                  if (module.type == 'analog') BoardAnalogClock(now: clock.now(), seconds: module.showSeconds, diameter: math.min(box.maxWidth, box.hasBoundedHeight ? box.maxHeight * .74 : 180)),
                  if (['voice', 'draw', 'steps', 'groups'].contains(module.type)) BoardActivity(module: module, onChange: onChange),
                  if (module.type == 'countdown') BoardCountdown(module: module, now: clock.now()),
                  if (module.type == 'lesson') const BoardLesson(),
                  if (module.type == 'qr') BoardQr(module: module),
                  if (module.type == 'instruction')
                    Text(
                      (module['text'] ?? '') as String,
                      textAlign: TextAlign.center,
                      style: display.copyWith(fontSize: LatteTextSize.headline, color: text),
                    ),
                  if (timer)
                    _TimerConsole(
                      horizontal: box.maxWidth >= 280 || (box.hasBoundedHeight && box.maxWidth >= 150 && box.maxWidth >= box.maxHeight * 1.8),
                      display: module.type == 'timer'
                          ? BoardTimerDial(seconds: seconds, onAdjust: onAdjust)
                          : Text(
                              formatTimer(seconds),
                              style: display.copyWith(fontSize: LatteTextSize.boardClock, color: text),
                            ),
                      actions: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: LatteSpace.sm,
                        children: [
                          FButton(
                            size: FButtonSizeVariant.sm,
                            mainAxisSize: MainAxisSize.min,
                            onPress: seconds == 0 && module.type == 'timer' ? null : onToggle,
                            prefix: Icon(running ? FLucideIcons.pause : FLucideIcons.play),
                            child: Text(running ? translations.board.pause : translations.board.start),
                          ),
                          IconAction(icon: FLucideIcons.rotateCcw, label: translations.common.reset, onPress: onReset),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
          // Keep the text legible when homework expands in a fixed-height free layout.
          if (module.type == 'lesson' && box.hasBoundedHeight) {
            return Center(child: SingleChildScrollView(primary: false, child: content));
          }
          return content;
        },
      ),
    );
    return showModuleTitles
        ? card
        : Semantics(
            container: true,
            explicitChildNodes: true,
            label: moduleNames[module.type] ?? translations.board.module,
            child: card,
          );
  }
}

/// Reflows playback controls beside the digits in a wide or shallow card.
class _TimerConsole extends StatelessWidget {
  const _TimerConsole({required this.horizontal, required this.display, required this.actions});
  final bool horizontal;
  final Widget display;
  final Widget actions;

  @override
  Widget build(BuildContext context) => horizontal
      ? Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: LatteSpace.md,
          children: [
            Flexible(
              child: FittedBox(fit: BoxFit.scaleDown, child: display),
            ),
            Flexible(child: actions),
          ],
        )
      : Column(mainAxisSize: MainAxisSize.min, spacing: LatteSpace.sm, children: [display, actions]);
}
