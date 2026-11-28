import 'dart:async';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/board/data/board_photo.dart';
import 'package:cafe_latte/features/board/presentation/board_background.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:uuid/uuid.dart';

/// Names of the modules a class screen can show.
final Map<String, String> moduleNames = {
  'clock': translations.board.clock,
  'timer': translations.board.timer,
  'instruction': translations.board.instruction,
};

/// Icons of the modules a class screen can show.
const Map<String, IconData> moduleIcons = {
  'clock': FLucideIcons.clock,
  'timer': FLucideIcons.timer,
  'instruction': FLucideIcons.messageSquareText,
};

/// Editor of a class screen, from which it is projected.
class BoardPage extends ConsumerStatefulWidget {
  /// Creates the editor for [entry], or for a new screen.
  const BoardPage({super.key, this.entry});

  /// Screen being edited, or null for a new one.
  final Entry? entry;
  @override
  ConsumerState<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends ConsumerState<BoardPage> {
  Json get old => widget.entry?.data ?? {};
  late final name = TextEditingController(text: old['title'] as String? ?? '');
  late String background = old['layout']?['background'] as String? ?? 'chalk';
  late int columns = old['layout']?['columns'] as int? ?? 2;
  late List<Json> modules = [
    for (final m in (old['layout']?['widgets'] as List? ?? [])) Json.from(m as Map),
  ];
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> configure(String type, [Json? current]) async {
    final Json? configured = await showFDialog<Json>(
      context: context,
      builder: (context, style, animation) => _ModuleDialog(type: type, current: current, animation: animation),
    );
    if (configured == null || !mounted) {
      return;
    }
    setState(() {
      if (current == null) {
        modules.add(configured);
      } else {
        modules[modules.indexOf(current)] = configured;
      }
    });
  }

  void save() {
    if (name.text.trim().isEmpty) {
      feedback(context, translations.board.nameRequired);
      return;
    }
    try {
      ref.read(workspaceProvider).save(widget.entry?.id ?? const Uuid().v4(), {
        ...old,
        'kind': 'board',
        'title': name.text.trim(),
        'layout': {
          ...?old['layout'] as Json?,
          'columns': columns,
          'background': background,
          'widgets': modules,
        },
      }, before: widget.entry);
      Navigator.pop(context);
    } catch (e) {
      feedback(context, message(e));
    }
  }

  Future<void> remove() async {
    final Workspace w = ref.read(workspaceProvider);
    final String id = widget.entry!.id;
    try {
      w.save(id, old, before: widget.entry, deleted: true);
      undoableFeedback(
        context,
        translations.board.deleted(title: widget.entry!.title),
        () {
          try {
            w.undoRemove(id);
          } catch (e) {
            if (mounted) {
              feedback(context, message(e));
            }
          }
        },
      );
      Navigator.pop(context);
    } catch (e) {
      feedback(context, message(e));
    }
  }

  void project() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => _Projection(
        title: name.text,
        modules: modules,
        columns: columns,
        background: background,
        origin: ref.read(workspaceProvider).session?.origin ?? '',
      ),
    ),
  );

  void move(Json m, int offset) => setState(() {
    final int i = modules.indexOf(m);
    modules
      ..removeAt(i)
      ..insert(i + offset, m);
  });

  @override
  Widget build(BuildContext context) => SubPage(
    title: widget.entry == null ? translations.common.newBoard : translations.common.classBoard,
    actions: [
      if (widget.entry != null)
        IconAction(
          icon: FLucideIcons.trash2,
          label: translations.board.deleteBoard,
          color: LattePalette.light.danger,
          onPress: remove,
        ),
    ],
    children: [
      // A small preview of the board, like the green board heading the web page.
      DecoratedBox(
        decoration: BoxDecoration(
          color: background == 'slate' ? const Color(0xff344454) : chalkboard,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name.text.trim().isEmpty ? translations.common.board : name.text.trim(),
                      style: display.copyWith(fontSize: 22, color: LattePalette.light.cream),
                    ),
                  ),
                  FButton(
                    variant: FButtonVariant.secondary,
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    onPress: modules.isEmpty ? null : project,
                    prefix: const Icon(FLucideIcons.maximize2),
                    child: Text(translations.board.project),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (modules.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    translations.board.emptyHint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xffdbe5d5)),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in modules)
                      _ModuleChip(
                        module: m,
                        onPress: () => configure(m['type'] as String, m),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      PaperPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CardTitle(
              text: translations.board.settings,
              icon: FLucideIcons.slidersHorizontal,
            ),
            const SizedBox(height: 16),
            FTextField(
              control: FTextFieldControl.managed(
                controller: name,
                onChange: (_) => setState(() {}),
              ),
              label: Text(translations.board.name),
            ),
            const SizedBox(height: 16),
            Text(
              translations.board.columns,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Segmented<int>(
                label: translations.board.columns,
                values: {1: translations.board.oneColumn, 2: '2', 3: '3'},
                value: columns,
                onChanged: (i) => setState(() => columns = i),
              ),
            ),
            const SizedBox(height: 16),
            FSelect<String>(
              label: Text(translations.board.background),
              items: {
                for (final entry in boardBackgrounds.entries) entry.value: entry.key,
              },
              control: FSelectControl.managed(
                initial: background,
                onChange: (value) => setState(() => background = value ?? background),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      PaperPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CardTitle(
              text: translations.board.modules,
              icon: FLucideIcons.layoutGrid,
            ),
            const SizedBox(height: 14),
            if (modules.isNotEmpty) ...[
              FTileGroup(
                children: [
                  for (final m in modules)
                    FTile(
                      onPress: moduleNames.containsKey(m['type']) ? () => configure(m['type'] as String, m) : null,
                      prefix: Icon(
                        moduleIcons[m['type']] ?? FLucideIcons.layoutGrid,
                      ),
                      title: Text(moduleNames[m['type']] ?? translations.board.module),
                      subtitle: m['type'] == 'clock'
                          ? null
                          : Text(
                              (m['text'] ?? (m['type'] == 'timer' ? '${m['minutes']} min' : '')) as String,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                      suffix: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconAction(
                            icon: FLucideIcons.arrowUp,
                            label: translations.board.moveUp,
                            onPress: modules.first == m ? null : () => move(m, -1),
                          ),
                          IconAction(
                            icon: FLucideIcons.x,
                            label: translations.board.removeModule,
                            onPress: () => setState(() => modules.remove(m)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in moduleNames.entries)
                  FButton(
                    variant: FButtonVariant.outline,
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    prefix: const Icon(FLucideIcons.plus),
                    onPress: () => configure(m.key),
                    child: Text(m.value),
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      FButton(
        onPress: save,
        prefix: const Icon(FLucideIcons.save),
        child: Text(translations.common.save),
      ),
    ],
  );
}

class _ModuleChip extends StatelessWidget {
  const _ModuleChip({required this.module, required this.onPress});
  final Json module;
  final VoidCallback onPress;
  @override
  Widget build(BuildContext context) {
    final timer = module['type'] == 'timer';
    return FTappable(
      onPress: onPress,
      semanticsLabel: moduleNames[module['type']],
      child: Container(
        width: 140,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: timer ? const Color(0xffefe3bf) : const Color(0x33ffffff),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  moduleIcons[module['type']] ?? FLucideIcons.layoutGrid,
                  size: 14,
                  color: timer ? chalkAccent : LattePalette.light.cream,
                ),
                const SizedBox(width: 5),
                Text(
                  moduleNames[module['type']] ?? translations.board.module,
                  style: TextStyle(
                    fontSize: 12,
                    color: timer ? chalkAccent : LattePalette.light.cream,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              (switch (module['type']) {
                'clock' => DateFormat('HH:mm', 'fr_FR').format(DateTime.now()),
                'timer' => '${module['minutes'] ?? 5}:00',
                _ => module['text'] ?? '',
              }) as String,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: display.copyWith(
                fontSize: module['type'] == 'instruction' ? 16 : 26,
                color: timer ? LattePalette.light.ink : LattePalette.light.cream,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleDialog extends StatefulWidget {
  const _ModuleDialog({
    required this.type,
    this.current,
    required this.animation,
  });
  final String type;
  final Json? current;
  final Animation<double> animation;
  @override
  State<_ModuleDialog> createState() => _ModuleDialogState();
}

class _ModuleDialogState extends State<_ModuleDialog> {
  late final field = TextEditingController(
    text: (widget.type == 'timer' ? '${widget.current?['minutes'] ?? 5}' : widget.current?['text'] ?? '') as String?,
  );
  String? error;
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void submit() {
    final int? minutes = int.tryParse(field.text.trim());
    if (widget.type == 'timer' && (minutes == null || minutes < 1 || minutes > 180)) {
      setState(() => error = translations.board.timerRange);
      return;
    }
    if (widget.type == 'instruction' && field.text.trim().isEmpty) {
      setState(() => error = translations.board.instructionRequired);
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      ...?widget.current,
      'id': widget.current?['id'] ?? const Uuid().v4(),
      'type': widget.type,
      if (widget.type == 'instruction') 'text': field.text.trim(),
      if (widget.type == 'timer') 'minutes': minutes,
    });
  }

  @override
  Widget build(BuildContext context) => FDialog(
    animation: widget.animation,
    builder: (context, style) => Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Text(
            moduleNames[widget.type]!,
            style: display.copyWith(fontSize: 24),
          ),
          if (widget.type == 'clock')
            Text(
              translations.board.clockHint,
              style: TextStyle(color: LattePalette.light.muted),
            )
          else if (widget.type == 'timer')
            FTextField(
              control: FTextFieldControl.managed(controller: field),
              label: Text(translations.board.timerMinutes),
              keyboardType: TextInputType.number,
              error: error == null ? null : Text(error!),
              onSubmit: (_) => submit(),
            )
          else
            FTextField.multiline(
              control: FTextFieldControl.managed(controller: field),
              label: Text(translations.board.instructionText),
              error: error == null ? null : Text(error!),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              FButton(
                variant: FButtonVariant.outline,
                mainAxisSize: MainAxisSize.min,
                onPress: () => Navigator.pop(context),
                child: Text(translations.common.cancel),
              ),
              FButton(
                mainAxisSize: MainAxisSize.min,
                onPress: submit,
                child: Text(translations.board.confirm),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Projection extends StatefulWidget {
  const _Projection({
    required this.title,
    required this.modules,
    required this.columns,
    required this.background,
    required this.origin,
  });
  final String title;
  final List<Json> modules;
  final int columns;
  final String background;
  final String origin;
  @override
  State<_Projection> createState() => _ProjectionState();
}

class _ProjectionState extends State<_Projection> {
  /// Redraws the clock and running timers every second.
  late final Timer ticker;
  final running = <String, DateTime>{};
  final remaining = <String, int>{};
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

  int seconds(Json m) {
    final DateTime? end = running[m['id']];
    return end == null
        ? (remaining[m['id']] ?? (m['minutes'] as int? ?? 5) * 60)
        : (end.difference(DateTime.now()).inMilliseconds / 1000).ceil().clamp(
            0,
            86400,
          );
  }

  @override
  Widget build(BuildContext context) => FScaffold(
    childPad: false,
    scaffoldStyle: const .delta(backgroundColor: chalkboard),
    header: FHeader.nested(
      title: Text(widget.title, style: TextStyle(color: LattePalette.light.cream)),
      style: .delta(
        titleTextStyle: .delta(color: LattePalette.light.cream),
        actionStyle: .delta(
          iconStyle: .delta([.all(.delta(color: LattePalette.light.cream))]),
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
      source: widget.background,
      origin: widget.origin,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final int cols = widget.columns.clamp(
              1,
              (box.maxWidth / 230).floor().clamp(1, 3),
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final m in widget.modules)
                    SizedBox(
                      width: (box.maxWidth - 28 - 12 * (cols - 1)) / cols,
                      child: _ProjectedModule(
                        module: m,
                        seconds: seconds(m),
                        running: running.containsKey(m['id']),
                        onToggle: () => toggle(m),
                        onReset: () => reset(m),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );

  /// Starts or pauses the timer of module [m].
  void toggle(Json m) => setState(() {
    final String id = m['id'] as String;
    if (running.containsKey(id)) {
      remaining[id] = seconds(m);
      running.remove(id);
    } else {
      running[id] = DateTime.now().add(Duration(seconds: seconds(m)));
    }
  });

  /// Puts the timer of module [m] back to its full duration.
  void reset(Json m) => setState(() {
    running.remove(m['id']);
    remaining.remove(m['id']);
  });
}

/// One projected module, with the same cards as the web projection: glassy green for the clock, warm paper for the timer.
class _ProjectedModule extends StatelessWidget {
  /// Creates the card of [module].
  const _ProjectedModule({
    required this.module,
    required this.seconds,
    required this.running,
    required this.onToggle,
    required this.onReset,
  });

  /// Module settings.
  final Json module;

  /// Seconds left on a timer.
  final int seconds;

  /// Whether the timer is running.
  final bool running;

  /// Starts or pauses the timer.
  final VoidCallback onToggle;

  /// Puts the timer back to its full duration.
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final bool timer = module['type'] == 'timer';
    final bool light = timer || module['type'] == 'instruction';
    final Color text = light ? LattePalette.light.ink : LattePalette.light.cream;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: timer
            ? const Color(0xffefe3bf)
            : light
            ? LattePalette.light.cream
            : const Color(0x33ffffff),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x22ffffff)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                moduleIcons[module['type']] ?? FLucideIcons.layoutGrid,
                size: 16,
                color: light ? chalkAccent : LattePalette.light.cream,
              ),
              const SizedBox(width: 6),
              Text(
                moduleNames[module['type']] ?? translations.board.module,
                style: TextStyle(color: light ? chalkAccent : LattePalette.light.cream),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (module['type'] == 'clock') ...[
            Text(
              DateFormat('HH:mm', 'fr_FR').format(DateTime.now()),
              style: display.copyWith(fontSize: 56, color: text),
            ),
            Text(
              DateFormat('EEEE d MMMM', 'fr_FR').format(DateTime.now()),
              style: TextStyle(color: text),
            ),
          ],
          if (module['type'] == 'instruction')
            Text(
              (module['text'] ?? '') as String,
              textAlign: TextAlign.center,
              style: display.copyWith(fontSize: 28, color: text),
            ),
          if (timer) ...[
            Text(
              '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
              style: display.copyWith(fontSize: 56, color: text),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                FButton(
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  onPress: seconds == 0 ? null : onToggle,
                  prefix: Icon(running ? FLucideIcons.pause : FLucideIcons.play),
                  child: Text(running ? translations.board.pause : translations.board.start),
                ),
                IconAction(
                  icon: FLucideIcons.rotateCcw,
                  label: translations.common.reset,
                  onPress: onReset,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
