import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/theme/text_scale.dart';
import 'package:cafe_latte/design/widgets/exit_sheet.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/footer_action.dart';
import 'package:cafe_latte/design/widgets/form_validation.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/board/data/board_photo.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/features/board/domain/board_lesson_provider.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/board/presentation/board_activities.dart';
import 'package:cafe_latte/features/board/presentation/board_analog_clock.dart';
import 'package:cafe_latte/features/board/presentation/board_arrange.dart';
import 'package:cafe_latte/features/board/presentation/board_background.dart';
import 'package:cafe_latte/features/board/presentation/board_canvas.dart';
import 'package:cafe_latte/features/board/presentation/board_module_dialog.dart';
import 'package:cafe_latte/features/board/presentation/board_projection.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:uuid/uuid.dart';

/// Names of the modules a class screen can show.
final Map<String, String> moduleNames = {
  'clock': translations.board.clock,
  'analog': translations.board.analog,
  'timer': translations.board.timer,
  'stopwatch': translations.board.stopwatch,
  'countdown': translations.board.countdown,
  'instruction': translations.board.instruction,
  'steps': translations.board.steps,
  'lesson': translations.board.lesson,
  'qr': translations.board.qr,
  'voice': translations.board.voice,
  'draw': translations.board.draw,
  'groups': translations.board.groups,
};

/// Icons of the modules a class screen can show.
const Map<String, IconData> moduleIcons = {
  'clock': FLucideIcons.rectangleEllipsis,
  'analog': FLucideIcons.clock,
  'timer': FLucideIcons.timer,
  'stopwatch': FLucideIcons.watch,
  'countdown': FLucideIcons.hourglass,
  'instruction': FLucideIcons.messageSquareText,
  'steps': FLucideIcons.listOrdered,
  'lesson': FLucideIcons.bookOpen,
  'qr': FLucideIcons.qrCode,
  'voice': FLucideIcons.volume1,
  'draw': FLucideIcons.shuffle,
  'groups': FLucideIcons.usersRound,
};

/// Families of modules, as the editor offers them.
Map<String, List<String>> get moduleFamilies => {
  translations.board.familyTime: ['clock', 'analog', 'timer', 'stopwatch', 'countdown'],
  translations.board.familyContent: ['instruction', 'steps', 'lesson', 'qr'],
  translations.board.familyClass: ['voice', 'draw', 'groups'],
};

/// Editor of a class screen, from which it is projected.
class BoardPage extends ConsumerStatefulWidget {
  /// Creates the editor for [entry], or for a new screen.
  const BoardPage({super.key, this.entry, required this.onOpenLesson});

  /// Opens a lesson in the notebook while retaining this screen's unsaved settings.
  final Future<void> Function(Entry) onOpenLesson;

  /// Screen being edited, or null for a new one.
  final Entry? entry;
  @override
  ConsumerState<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends ConsumerState<BoardPage> {
  Json get old => widget.entry?.data ?? {};
  final GlobalKey<FormState> form = GlobalKey<FormState>();
  final FocusNode nameFocus = FocusNode();
  late final TextEditingController name = TextEditingController(text: old['title'] as String? ?? '');

  /// Appearance and arrangement being edited.
  late BoardLayout layout = BoardLayout.fromJson(old['layout'] as Json?);

  /// Modules in reading order, changed in place by the editor.
  late final List<BoardModule> modules = [
    for (final m in (old['layout']?['widgets'] as List? ?? [])) BoardModule.from(m as Map),
  ];

  /// Origin of the synchronization server, used to load daily images.
  String get origin => ref.read(workspaceProvider).session?.origin ?? '';

  @override
  void initState() {
    super.initState();
    if (layout.free) {
      placeModules(modules, layout.columns);
    }
    saved = draft;
  }

  /// Settings at the opening of the editor, compared with [draft] to find unsaved changes.
  late final String saved;

  /// Everything the save button would write.
  String get draft => jsonEncode([name.text.trim(), layout.toJson(modules)]);

  /// Keeps a single exit sheet open when the back button is pressed again.
  bool leaving = false;

  /// Leaves the editor, asking first what to do with unsaved changes.
  Future<void> leave() async {
    if (leaving) {
      return;
    }
    if (draft == saved) {
      Navigator.pop(context);
      return;
    }
    leaving = true;
    final ExitChoice? choice = await askExit(context);
    leaving = false;
    if (!mounted) {
      return;
    }
    if (choice == ExitChoice.save) {
      save();
    } else if (choice == ExitChoice.discard) {
      Navigator.pop(context);
    }
  }

  /// Applies new settings, keeping both arrangements available when switching to free placement.
  void setLayout(BoardLayout next) => setState(() {
    if (next.free && !layout.free) {
      placeModules(modules, next.columns);
    }
    layout = next;
  });

  @override
  void dispose() {
    nameFocus.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> configure(String type, [BoardModule? current]) async {
    final BoardModule? configured = await showFDialog<BoardModule>(
      context: context,
      builder: (context, style, animation) => BoardModuleDialog(
        type: type,
        current: current,
        animation: animation,
        columns: layout.columns,
        grid: !layout.free,
        links: [
          for (final Entry entry in ref.read(workspaceProvider).entries)
            if (entry.kind == 'link' && !entry.deleted && entry.data['url'] is String) entry,
        ],
      ),
    );
    if (configured == null || !mounted) {
      return;
    }
    setState(() {
      if (current == null) {
        modules.add(configured);
        if (layout.free) {
          placeModules(modules, layout.columns);
        }
      } else {
        modules[modules.indexOf(current)] = configured;
      }
    });
  }

  void save() {
    if (!validateNotebookForm(form, focus: nameFocus)) {
      return;
    }
    try {
      ref.read(workspaceProvider).save(widget.entry?.id ?? const Uuid().v4(), {
        ...old,
        'kind': 'board',
        'title': name.text.trim(),
        'layout': layout.toJson(modules, old['layout'] as Json?),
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
    final Entry? selected = await Navigator.push<Entry>(
      context,
      MaterialPageRoute(
        builder: (_) => BoardProjection(title: name.text, modules: modules, layout: layout, origin: origin),
      ),
    );
    if (mounted) {
      setState(() {});
      if (selected != null) {
        final Workspace workspace = ref.read(workspaceProvider);
        final Entry? entry = workspace.entries.where((entry) => entry.id == selected.id && !entry.deleted).firstOrNull;
        if (entry != null) {
          await widget.onOpenLesson(entry);
        }
      }
    }
  }

  /// Arranges the modules on the whole display, where a finger has room to move them.
  Future<void> arrange() async {
    final BoardLayout? arranged = await Navigator.push<BoardLayout>(
      context,
      MaterialPageRoute(
        builder: (_) => BoardArrange(layout: layout, modules: modules, origin: origin),
      ),
    );
    if (mounted) {
      setState(() => layout = arranged ?? layout);
    }
  }

  void move(BoardModule m, int offset) => setState(() {
    final int i = modules.indexOf(m);
    modules
      ..removeAt(i)
      ..insert(i + offset, m);
  });

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) {
        leave();
      }
    },
    child: SubPage(
      footer: FooterAction.save(onPress: save),
      formKey: form,
      title: widget.entry == null ? translations.common.newBoard : translations.common.classBoard,
      actions: [
        if (widget.entry != null) DeleteAction(label: translations.board.deleteBoard, onPress: remove),
      ],
      formFields: [
        _BoardPreview(
          title: name.text.trim(),
          layout: layout,
          modules: modules,
          origin: origin,
          onProject: project,
          onArrange: arrange,
          onConfigure: (module) => configure(module.type, module),
        ),
        const SizedBox(height: LatteSpace.lg),
        _BoardSettings(
          layout: layout,
          name: name,
          nameFocus: nameFocus,
          onNameChanged: () => setState(() {}),
          onChanged: setLayout,
        ),
      ],
      children: [
        const SizedBox(height: LatteSpace.lg),
        _ModuleList(
          modules: modules,
          onConfigure: configure,
          onMoveUp: (module) => move(module, -1),
          onRemove: (module) => setState(() => modules.remove(module)),
        ),
      ],
    ),
  );
}

/// A small preview of the board, like the green board heading the web page.
class _BoardPreview extends StatelessWidget {
  const _BoardPreview({
    required this.title,
    required this.layout,
    required this.modules,
    required this.origin,
    required this.onProject,
    required this.onArrange,
    required this.onConfigure,
  });

  /// Name of the screen, or an empty string before it is named.
  final String title;

  /// Appearance and arrangement of the screen.
  final BoardLayout layout;

  /// Modules shown on the board.
  final List<BoardModule> modules;

  /// Origin of the synchronization server, used to load daily images.
  final String origin;

  /// Opens the projection.
  final VoidCallback onProject;

  /// Opens the page that moves and resizes the modules of a free screen.
  final VoidCallback onArrange;

  /// Opens the settings of a module.
  final void Function(BoardModule module) onConfigure;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(LatteRadius.lg),
    child: BoardBackground(
      source: layout.background,
      fit: layout.backgroundFit,
      origin: origin,
      expand: false,
      child: Padding(
        padding: const EdgeInsets.all(LatteSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final Widget heading = Text(
                  title.isEmpty ? translations.common.board : title,
                  style: display.copyWith(fontSize: LatteTextSize.title, color: LattePalette.light.page),
                );
                final Widget project = FButton(
                  variant: FButtonVariant.secondary,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  onPress: modules.isEmpty ? null : onProject,
                  prefix: const Icon(FLucideIcons.maximize2),
                  child: Text(translations.board.project),
                );
                return box.maxWidth < context.textWidth(275)
                    ? Column(crossAxisAlignment: .start, spacing: LatteSpace.sm, children: [heading, project])
                    : Row(
                        spacing: LatteSpace.sm,
                        children: [
                          Expanded(child: heading),
                          project,
                        ],
                      );
              },
            ),
            const SizedBox(height: LatteSpace.md),
            if (modules.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: LatteSpace.xl),
                child: Text(
                  translations.board.emptyHint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xffdbe5d5)),
                ),
              )
            else
              BoardCanvas(
                modules: modules,
                columns: layout.columns,
                free: layout.free,
                builder: (module) => BoardModuleChip(
                  module: module,
                  cardOpacity: layout.cardOpacity,
                  showModuleTitles: layout.showModuleTitles,
                  onPress: () => onConfigure(module),
                ),
              ),
            if (layout.free && modules.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: LatteSpace.md),
                child: FButton(
                  variant: FButtonVariant.secondary,
                  onPress: onArrange,
                  prefix: const Icon(FLucideIcons.move),
                  child: Flexible(child: Text(translations.board.arrange)),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Name, placement and appearance of the screen.
class _BoardSettings extends StatelessWidget {
  const _BoardSettings({
    required this.layout,
    required this.name,
    required this.nameFocus,
    required this.onNameChanged,
    required this.onChanged,
  });

  /// Settings being edited.
  final BoardLayout layout;

  /// Name of the screen.
  final TextEditingController name;

  /// Focus of the name, moved there when the name is missing.
  final FocusNode nameFocus;

  /// Redraws the preview title as the name is typed.
  final VoidCallback onNameChanged;

  /// Applies changed settings.
  final ValueChanged<BoardLayout> onChanged;

  @override
  Widget build(BuildContext context) => PaperPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardTitle(
          text: translations.board.settings,
          icon: FLucideIcons.slidersHorizontal,
        ),
        const SizedBox(height: LatteSpace.lg),
        FTextFormField(
          focusNode: nameFocus,
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          validator: (v) => (v ?? '').trim().isEmpty ? translations.board.nameRequired : null,
          control: FTextFieldControl.managed(
            controller: name,
            onChange: (_) => onNameChanged(),
          ),
          label: Text(translations.board.name),
        ),
        const SizedBox(height: LatteSpace.lg),
        Segmented<bool>(
          label: translations.board.placement,
          minimumChoiceWidth: 119,
          icons: const {false: FLucideIcons.grid2x2, true: FLucideIcons.move},
          wrapLabels: true,
          values: {false: translations.board.grid, true: translations.board.free},
          value: layout.free,
          expand: true,
          onChanged: (free) => onChanged(layout.copyWith(free: free)),
        ),
        const SizedBox(height: LatteSpace.lg),
        if (!layout.free) ...[
          Text(
            translations.board.columns,
            style: const TextStyle(fontWeight: LatteWeight.semibold),
          ),
          const SizedBox(height: LatteSpace.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: Segmented<int>(
              label: translations.board.columns,
              values: const {1: '1', 2: '2', 3: '3'},
              value: layout.columns,
              onChanged: (columns) => onChanged(layout.copyWith(columns: columns)),
            ),
          ),
          const SizedBox(height: LatteSpace.lg),
        ],
        Text(translations.appearance.title, style: const TextStyle(fontWeight: LatteWeight.semibold)),
        const SizedBox(height: LatteSpace.sm),
        FSelect<String>(
          label: Text(translations.board.background),
          items: {
            for (final entry in boardBackgrounds.entries) entry.value: entry.key,
          },
          control: FSelectControl.managed(
            initial: layout.background,
            onChange: (background) => onChanged(layout.copyWith(background: background)),
          ),
        ),
        const SizedBox(height: LatteSpace.lg),
        if (layout.background != 'chalk' && layout.background != 'slate') ...[
          FSelect<BoxFit>(
            label: Text(translations.board.backgroundFit),
            items: {translations.board.fillScreen: BoxFit.cover, translations.board.entireImage: BoxFit.contain},
            control: FSelectControl.managed(
              initial: layout.backgroundFit,
              onChange: (fit) => onChanged(layout.copyWith(backgroundFit: fit)),
            ),
          ),
          const SizedBox(height: LatteSpace.lg),
        ],
        // Recreate the managed controller when the track changes width. A reattached
        // ForUI slider otherwise reports a form edit during the layout pass.
        LayoutBuilder(
          builder: (_, box) => FSlider(
            key: ValueKey(box.maxWidth),
            label: Text('${translations.board.cardOpacity} · ${layout.cardOpacity} %'),
            semanticValueFormatterCallback: (value) => '${(40 + value * 60).round()} %',
            control: .managedContinuous(
              initial: FSliderValue(max: (layout.cardOpacity - 40) / 60),
              onChange: (value) => onChanged(layout.copyWith(cardOpacity: (40 + value.max * 60).round())),
            ),
          ),
        ),
        const SizedBox(height: LatteSpace.md),
        FCheckbox(
          label: Text(translations.board.showModuleTitles),
          value: layout.showModuleTitles,
          onChange: (show) => onChanged(layout.copyWith(showModuleTitles: show)),
        ),
      ],
    ),
  );
}

/// Modules of the screen, with the buttons that add new ones by family.
class _ModuleList extends StatelessWidget {
  const _ModuleList({
    required this.modules,
    required this.onConfigure,
    required this.onMoveUp,
    required this.onRemove,
  });

  /// Modules in reading order.
  final List<BoardModule> modules;

  /// Opens the settings of a new module of a type, or of an existing module.
  final void Function(String type, [BoardModule? module]) onConfigure;

  /// Moves a module one place up.
  final ValueChanged<BoardModule> onMoveUp;

  /// Removes a module from the screen.
  final ValueChanged<BoardModule> onRemove;

  @override
  Widget build(BuildContext context) => PaperPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardTitle(
          text: translations.board.modules,
          icon: FLucideIcons.layoutGrid,
        ),
        const SizedBox(height: LatteSpace.lg),
        if (modules.isNotEmpty) ...[
          FTileGroup(
            children: [
              for (final m in modules)
                FTile(
                  onPress: moduleNames.containsKey(m.type) ? () => onConfigure(m.type, m) : null,
                  prefix: Icon(
                    moduleIcons[m.type] ?? FLucideIcons.layoutGrid,
                  ),
                  title: Text(moduleNames[m.type] ?? translations.board.module),
                  subtitle: ['clock', 'analog'].contains(m.type)
                      ? null
                      : Text(
                          switch (m.type) {
                            'instruction' => m.text,
                            'timer' => formatTimer(timerSeconds(m)),
                            _ => activityValue(m),
                          },
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                  suffix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconAction(
                        icon: FLucideIcons.arrowUp,
                        label: translations.board.moveUp,
                        onPress: modules.first == m ? null : () => onMoveUp(m),
                      ),
                      IconAction(
                        icon: FLucideIcons.x,
                        label: translations.board.removeModule,
                        onPress: () => onRemove(m),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: LatteSpace.lg),
        ],
        for (final MapEntry<String, List<String>> family in moduleFamilies.entries) ...[
          Text(
            family.key,
            style: TextStyle(fontSize: LatteTextSize.sm, fontWeight: LatteWeight.semibold, color: context.palette.muted),
          ),
          const SizedBox(height: LatteSpace.sm),
          Wrap(
            spacing: LatteSpace.sm,
            runSpacing: LatteSpace.sm,
            children: [
              for (final String type in family.value)
                FButton(
                  variant: FButtonVariant.outline,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  prefix: Icon(moduleIcons[type]),
                  onPress: () => onConfigure(type),
                  child: Flexible(child: Text(moduleNames[type]!, textAlign: TextAlign.center)),
                ),
            ],
          ),
          const SizedBox(height: LatteSpace.md),
        ],
      ],
    ),
  );
}

/// Opaque paper colours distinguish activities in the editor and in projection, which keep the daytime palette.
Color modulePaper(Object? type, int opacity) => moduleSurface(type, LattePalette.light).withValues(alpha: opacity / 100);

/// Shares a single tick between editor clocks displaying seconds.
final StreamProvider<int> _previewTick = StreamProvider.autoDispose<int>((ref) => Stream<int>.periodic(const Duration(seconds: 1), (tick) => tick));

/// Displays the configured clock precision in the editor and in projection.
String clockTime(BoardModule module) => DateFormat(module.showSeconds ? 'HH:mm:ss' : 'HH:mm', 'fr_FR').format(clock.now());

/// A module drawn on the preview of the screen and on the page that arranges it.
class BoardModuleChip extends ConsumerWidget {
  /// Draws [module] with its current value.
  const BoardModuleChip({super.key, required this.module, required this.cardOpacity, required this.showModuleTitles, required this.onPress});

  /// Module settings.
  final BoardModule module;

  /// Percentage of the card surface that covers the background.
  final int cardOpacity;

  /// Includes the visual heading above each module.
  final bool showModuleTitles;

  /// Configures the module, or selects it.
  final VoidCallback onPress;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (['clock', 'analog'].contains(module.type)) {
      ref.watch(_previewTick);
    }
    final BoardLessonSelection? lesson = module.type == 'lesson' ? ref.watch(boardLessonProvider) : null;
    final Color label = LattePalette.light.muted;
    return FTappable(
      onPress: onPress,
      semanticsLabel: moduleNames[module.type],
      child: Container(
        padding: const EdgeInsets.all(LatteSpace.sm),
        decoration: BoxDecoration(
          color: modulePaper(module.type, cardOpacity),
          borderRadius: BorderRadius.circular(LatteRadius.md),
        ),
        child: LayoutBuilder(
          builder: (context, box) => FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              // Small cards shrink their content; wide ones give it their whole width.
              width: box.hasBoundedWidth ? max(context.textWidth(130), box.maxWidth) : context.textWidth(130),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showModuleTitles) ...[
                    Row(
                      children: [
                        Icon(
                          moduleIcons[module.type] ?? FLucideIcons.layoutGrid,
                          size: 14,
                          color: label,
                        ),
                        const SizedBox(width: LatteSpace.xs),
                        Flexible(
                          child: Text(
                            moduleNames[module.type] ?? translations.board.module,
                            style: TextStyle(fontSize: LatteTextSize.xs, color: label),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: LatteSpace.xs),
                  ],
                  if (module.type == 'analog')
                    Center(
                      child: BoardAnalogClock(now: clock.now(), seconds: module.showSeconds, diameter: 65),
                    )
                  else
                    Text(
                      (switch (module.type) {
                        'clock' => clockTime(module),
                        'timer' => formatTimer(timerSeconds(module)),
                        'stopwatch' => formatTimer(0),
                        'instruction' => module['text'] ?? '',
                        'lesson' => lesson?.entry.lessonHeading ?? translations.board.noLessonShort,
                        _ => activityValue(module),
                      }) as String,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: display.copyWith(
                        fontSize: module.type == 'instruction' ? 16 : 26,
                        color: LattePalette.light.ink,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
