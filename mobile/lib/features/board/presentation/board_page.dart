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
import 'package:cafe_latte/features/board/domain/board_draw.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/features/board/presentation/board_activities.dart';
import 'package:cafe_latte/features/board/presentation/board_background.dart';
import 'package:cafe_latte/features/board/presentation/board_canvas.dart';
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
  'voice': translations.board.voice,
  'draw': translations.board.draw,
};

/// Icons of the modules a class screen can show.
const Map<String, IconData> moduleIcons = {
  'clock': FLucideIcons.clock,
  'timer': FLucideIcons.timer,
  'instruction': FLucideIcons.messageSquareText,
  'voice': FLucideIcons.volume1,
  'draw': FLucideIcons.shuffle,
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

  /// Whether modules use their saved rectangles.
  late bool free = old['layout']?['mode'] == 'free';
  late List<Json> modules = [
    for (final m in (old['layout']?['widgets'] as List? ?? [])) Json.from(m as Map),
  ];
  @override
  void initState() {
    super.initState();
    if (free) {
      placeModules(modules, columns);
    }
  }

  /// Keeps both arrangements available when switching the board mode.
  void setFree(bool value) => setState(() {
    free = value;
    if (free) {
      placeModules(modules, columns);
    }
  });

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> configure(String type, [Json? current]) async {
    final Json? configured = await showFDialog<Json>(
      context: context,
      builder: (context, style, animation) => _ModuleDialog(type: type, current: current, animation: animation, columns: columns, grid: !free),
    );
    if (configured == null || !mounted) {
      return;
    }
    setState(() {
      if (current == null) {
        modules.add(configured);
        if (free) {
          placeModules(modules, columns);
        }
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
          'mode': free ? 'free' : 'grid',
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

  Future<void> project() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _Projection(
          title: name.text,
          modules: modules,
          columns: columns,
          free: free,
          background: background,
          origin: ref.read(workspaceProvider).session?.origin ?? '',
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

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
          color: background == 'slate' ? boardSlate : boardGreen,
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
                      style: display.copyWith(fontSize: 22, color: LattePalette.light.page),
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
                BoardCanvas(
                  modules: modules,
                  columns: columns,
                  free: free,
                  onPlace: (module, frame) => setState(() => module['frame'] = frame),
                  builder: (module) => _ModuleChip(module: module, placing: free, onPress: () => configure(module['type'] as String, module)),
                ),
              if (free && modules.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: BoardCaption(translations.board.freeHint),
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
            Segmented<bool>(label: translations.board.placement, values: {false: translations.board.grid, true: translations.board.free}, value: free, expand: true, onChanged: setFree),
            const SizedBox(height: 16),
            if (!free) ...[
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
            ],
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
                              m['type'] == 'voice' || m['type'] == 'draw' ? activityValue(m) : (m['text'] ?? (m['type'] == 'timer' ? '${m['minutes']} min' : '')) as String,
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

/// Opaque paper colours distinguish activities in the editor and in projection.
Color? _modulePaper(Object? type, {bool preview = false}) => switch (type) {
  'timer' => const Color(0xffefe3bf),
  'voice' => const Color(0xffe3eaf0),
  'draw' => const Color(0xfff3e5d4),
  'instruction' when !preview => LattePalette.light.page,
  _ => null,
};

class _ModuleChip extends StatelessWidget {
  const _ModuleChip({required this.module, required this.placing, required this.onPress});
  final Json module;

  /// Keeps the content clear of the placement handles in the corners.
  final bool placing;
  final VoidCallback onPress;
  @override
  Widget build(BuildContext context) {
    final Color? paper = _modulePaper(module['type'], preview: true);
    final Color label = paper == null ? LattePalette.light.page : LattePalette.light.muted;
    return FTappable(
      onPress: onPress,
      semanticsLabel: moduleNames[module['type']],
      child: Container(
        padding: placing ? const EdgeInsets.symmetric(horizontal: 36, vertical: 6) : const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: paper ?? const Color(0x33ffffff),
          borderRadius: BorderRadius.circular(8),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 130,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      moduleIcons[module['type']] ?? FLucideIcons.layoutGrid,
                      size: 14,
                      color: label,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        moduleNames[module['type']] ?? translations.board.module,
                        style: TextStyle(fontSize: 12, color: label),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  (switch (module['type']) {
                    'clock' => DateFormat('HH:mm', 'fr_FR').format(DateTime.now()),
                    'timer' => '${module['minutes'] ?? 5}:00',
                    'voice' || 'draw' => activityValue(module),
                    _ => module['text'] ?? '',
                  }) as String,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: display.copyWith(
                    fontSize: module['type'] == 'instruction' ? 16 : 26,
                    color: paper == null ? LattePalette.light.page : LattePalette.light.ink,
                  ),
                ),
              ],
            ),
          ),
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
    required this.columns,
    required this.grid,
  });

  /// Maximum number of grid columns this module can span.
  final int columns;

  /// Enables grid-specific placement controls.
  final bool grid;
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

  /// Grid choices are committed together with the module content.
  late int span = (widget.current?['span'] as int? ?? 1).clamp(1, widget.columns);
  late String voice = widget.current?['voice'] as String? ?? 'silent';
  late bool newRow = widget.current?['newRow'] == true;
  String? error;
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void submit() {
    final int? minutes = int.tryParse(field.text.trim());
    if (widget.type == 'timer' && (minutes == null || minutes < 1 || minutes > 240)) {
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
      if (widget.grid && widget.columns > 1) 'span': span,
      if (widget.grid) 'newRow': newRow,
      if (widget.type == 'voice') 'voice': voice,
      if (widget.type == 'draw') 'drawn': drawRound(field.text, (widget.current?['drawn'] as List? ?? []).cast<String>()).selected,
      if (widget.type == 'instruction' || widget.type == 'draw') 'text': field.text.trim(),
      if (widget.type == 'timer') 'minutes': minutes,
    });
  }

  @override
  Widget build(BuildContext context) => FDialog(
    animation: widget.animation,
    builder: (context, style) => SingleChildScrollView(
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
          else if (widget.type == 'voice')
            FSelect<String>(
              label: Text(translations.board.voice),
              items: {for (final level in voiceLabels.entries) level.value: level.key},
              control: FSelectControl.managed(initial: voice, onChange: (value) => setState(() => voice = value ?? voice)),
            )
          else
            FTextField.multiline(
              maxLength: 3000,
              control: FTextFieldControl.managed(controller: field),
              label: Text(widget.type == 'draw' ? translations.board.roster : translations.board.instructionText),
              error: error == null ? null : Text(error!),
            ),
          if (widget.grid && widget.columns > 1) ...[
            FSelect<int>(
              label: Text(translations.board.width),
              items: {for (int i = 1; i <= widget.columns; i++) (i == 1 ? translations.board.oneColumn : translations.board.columnCount(count: i)): i},
              control: FSelectControl.managed(initial: span, onChange: (value) => setState(() => span = value ?? span)),
            ),
            FCheckbox(label: Text(translations.board.newRow), value: newRow, onChange: (value) => setState(() => newRow = value)),
          ],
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
    required this.free,
    required this.background,
    required this.origin,
  });
  final String title;
  final List<Json> modules;
  final int columns;

  /// Uses saved free placement in projection.
  final bool free;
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
      source: widget.background,
      origin: widget.origin,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final Widget canvas = BoardCanvas(
              columns: widget.columns,
              modules: widget.modules,
              free: widget.free,
              builder: (module) => _ProjectedModule(
                module: module,
                seconds: seconds(module),
                running: running.containsKey(module['id']),
                onToggle: () => toggle(module),
                onReset: () => reset(module),
                onChange: (patch) => setState(() => module.addAll(patch)),
              ),
            );
            return widget.free
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    // Same proportions as the editor, with bands on other screens.
                    child: Center(
                      child: AspectRatio(aspectRatio: 16 / 9, child: canvas),
                    ),
                  )
                : SingleChildScrollView(padding: const EdgeInsets.all(14), child: canvas);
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
    required this.onChange,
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

  /// Updates the active voice level or draw round.
  final ValueChanged<Json> onChange;

  @override
  Widget build(BuildContext context) {
    final bool timer = module['type'] == 'timer';
    final Color? paper = _modulePaper(module['type']);
    final bool light = paper != null;
    final Color text = light ? LattePalette.light.ink : LattePalette.light.page;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: paper ?? const Color(0x33ffffff),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x22ffffff)),
      ),
      child: LayoutBuilder(
        builder: (context, box) => FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: box.maxWidth.clamp(220.0, double.infinity),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      moduleIcons[module['type']] ?? FLucideIcons.layoutGrid,
                      size: 16,
                      color: light ? chalkAccent : LattePalette.light.page,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        moduleNames[module['type']] ?? translations.board.module,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: light ? LattePalette.light.muted : LattePalette.light.page),
                      ),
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
                if (module['type'] == 'voice' || module['type'] == 'draw') BoardActivity(module: module, onChange: onChange),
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
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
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
          ),
        ),
      ),
    );
  }
}
