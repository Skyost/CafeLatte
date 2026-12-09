import 'dart:async';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/form_validation.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/board/data/board_photo.dart';
import 'package:cafe_latte/features/board/domain/board_draw.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/features/board/domain/board_lesson_provider.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/board/presentation/board_activities.dart';
import 'package:cafe_latte/features/board/presentation/board_analog_clock.dart';
import 'package:cafe_latte/features/board/presentation/board_background.dart';
import 'package:cafe_latte/features/board/presentation/board_canvas.dart';
import 'package:cafe_latte/features/board/presentation/board_projection.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show DateUtils, MaterialPageRoute;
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
      builder: (context, style, animation) => _ModuleDialog(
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

  void move(BoardModule m, int offset) => setState(() {
    final int i = modules.indexOf(m);
    modules
      ..removeAt(i)
      ..insert(i + offset, m);
  });

  @override
  Widget build(BuildContext context) => SubPage(
    formKey: form,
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
    formFields: [
      _BoardPreview(
        title: name.text.trim(),
        layout: layout,
        modules: modules,
        origin: origin,
        onProject: project,
        onPlace: (module, frame) => setState(() => module['frame'] = frame),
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
      const SizedBox(height: LatteSpace.xl),
      FButton(
        onPress: save,
        prefix: const Icon(FLucideIcons.check),
        child: Text(translations.common.save),
      ),
    ],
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
    required this.onPlace,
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

  /// Stores the frame of a module moved or resized on the board.
  final void Function(BoardModule module, Json frame) onPlace;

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
            Row(
              children: [
                Expanded(
                  child: Text(
                    title.isEmpty ? translations.common.board : title,
                    style: display.copyWith(fontSize: LatteTextSize.title, color: LattePalette.light.page),
                  ),
                ),
                FButton(
                  variant: FButtonVariant.secondary,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  onPress: modules.isEmpty ? null : onProject,
                  prefix: const Icon(FLucideIcons.maximize2),
                  child: Text(translations.board.project),
                ),
              ],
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
                snap: layout.snap,
                onPlace: onPlace,
                builder: (module) => _ModuleChip(
                  module: module,
                  placing: layout.free,
                  cardOpacity: layout.cardOpacity,
                  showModuleTitles: layout.showModuleTitles,
                  onPress: () => onConfigure(module),
                ),
              ),
            if (layout.free && modules.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: LatteSpace.sm),
                child: BoardCaption(translations.board.freeHint),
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
          icons: const {false: FLucideIcons.grid2x2, true: FLucideIcons.move},
          wrapLabels: true,
          values: {false: translations.board.grid, true: translations.board.free},
          value: layout.free,
          expand: true,
          onChanged: (free) => onChanged(layout.copyWith(free: free)),
        ),
        const SizedBox(height: LatteSpace.lg),
        if (layout.free) ...[
          FCheckbox(
            label: Text(translations.board.snap),
            value: layout.snap,
            onChange: (snap) => onChanged(layout.copyWith(snap: snap)),
          ),
          const SizedBox(height: LatteSpace.lg),
        ] else ...[
          Text(
            translations.board.columns,
            style: const TextStyle(fontWeight: LatteWeight.semibold),
          ),
          const SizedBox(height: LatteSpace.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: Segmented<int>(
              label: translations.board.columns,
              values: {1: translations.board.oneColumn, 2: '2', 3: '3'},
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
        FSlider(
          label: Text('${translations.board.cardOpacity} · ${layout.cardOpacity} %'),
          semanticValueFormatterCallback: (value) => '${(40 + value * 60).round()} %',
          control: .managedContinuous(
            initial: FSliderValue(max: (layout.cardOpacity - 40) / 60),
            onChange: (value) => onChanged(layout.copyWith(cardOpacity: (40 + value.max * 60).round())),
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
            style: TextStyle(fontSize: LatteTextSize.sm, fontWeight: LatteWeight.semibold, color: LattePalette.light.muted),
          ),
          const SizedBox(height: LatteSpace.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final String type in family.value)
                FButton(
                  variant: FButtonVariant.outline,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  prefix: Icon(moduleIcons[type]),
                  onPress: () => onConfigure(type),
                  child: Text(moduleNames[type]!),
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

class _ModuleChip extends ConsumerWidget {
  const _ModuleChip({required this.module, required this.placing, required this.cardOpacity, required this.showModuleTitles, required this.onPress});
  final BoardModule module;

  /// Keeps the content clear of the placement handles in the corners.
  final bool placing;
  final int cardOpacity;

  /// Includes the visual heading above each module.
  final bool showModuleTitles;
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
        padding: placing ? const EdgeInsets.symmetric(horizontal: 36, vertical: LatteSpace.sm) : const EdgeInsets.all(LatteSpace.sm),
        decoration: BoxDecoration(
          color: modulePaper(module.type, cardOpacity),
          borderRadius: BorderRadius.circular(LatteRadius.md),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 130,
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
                      'lesson' => switch (lesson?.entry) {
                        final Entry entry => (entry.data['lessonTitle'] as String? ?? '').trim().isEmpty ? entry.title : entry.data['lessonTitle'],
                        null => translations.board.noLessonShort,
                      },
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
    required this.links,
  });

  /// Links of the notebook offered to a QR code.
  final List<Entry> links;

  /// Maximum number of grid columns this module can span.
  final int columns;

  /// Enables grid-specific placement controls.
  final bool grid;
  final String type;
  final BoardModule? current;
  final Animation<double> animation;
  @override
  State<_ModuleDialog> createState() => _ModuleDialogState();
}

class _ModuleDialogState extends State<_ModuleDialog> {
  late final field = TextEditingController(
    text: (widget.type == 'timer' ? '${widget.current?['minutes'] ?? 5}' : widget.current?['text'] ?? '') as String?,
  );

  /// Grid choices are committed together with the module content.
  late int span = (widget.current?.span ?? 1).clamp(1, widget.columns);
  late String voice = widget.current?['voice'] as String? ?? 'silent';
  late bool newRow = widget.current?.newRow == true;

  /// Whether this clock includes seconds in its time display.
  late bool showSeconds = widget.current?['showSeconds'] == true;

  /// Seconds to add to the whole minutes of a timer's starting duration.
  late final timerRemainder = TextEditingController(text: '${widget.current?['seconds'] ?? 0}');

  /// Address of a QR code.
  late final url = TextEditingController(text: widget.current?['url'] as String? ?? '');

  /// Number of groups, or of members per group.
  late final amount = TextEditingController(text: '${widget.current?['groupValue'] ?? 4}');
  late String groupBy = widget.current?['groupBy'] as String? ?? 'count';
  late DateTime day = parseDay(widget.current?['date']) ?? DateUtils.dateOnly(clock.now()).add(const Duration(days: 7));
  String? error;
  @override
  void dispose() {
    field.dispose();
    timerRemainder.dispose();
    url.dispose();
    amount.dispose();
    super.dispose();
  }

  void submit() {
    final int? minutes = field.text.trim().isEmpty ? 0 : int.tryParse(field.text.trim());
    final int? seconds = timerRemainder.text.trim().isEmpty ? 0 : int.tryParse(timerRemainder.text.trim());
    final int? groupValue = int.tryParse(amount.text.trim());
    final Uri? address = Uri.tryParse(url.text.trim());
    final String? problem = switch (widget.type) {
      'timer' when !validTimerDuration(minutes, seconds) => translations.board.timerRange,
      'instruction' when field.text.trim().isEmpty => translations.board.instructionRequired,
      'groups' when groupValue == null || groupValue < 2 || groupValue > 30 => translations.board.groupValueRange,
      'qr' when address == null || !['http', 'https'].contains(address.scheme) || address.host.isEmpty || url.text.trim().length > 2000 => translations.board.qrInvalid,
      _ => null,
    };
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    final String text = field.text.trim();
    Navigator.pop(
      context,
      BoardModule({
        ...?widget.current,
        'id': widget.current?.id ?? const Uuid().v4(),
        'type': widget.type,
        if (widget.grid && widget.columns > 1) 'span': span,
        if (widget.grid) 'newRow': newRow,
        if (widget.type == 'voice') 'voice': voice,
        if (widget.type == 'draw') 'drawn': drawRound(field.text, (widget.current?['drawn'] as List? ?? []).cast<String>()).selected,
        if (['instruction', 'draw', 'steps', 'groups', 'countdown', 'qr'].contains(widget.type)) 'text': text,
        if (widget.type == 'clock' || widget.type == 'analog') 'showSeconds': showSeconds,
        if (widget.type == 'timer') ...{'minutes': minutes, 'seconds': seconds},
        if (widget.type == 'countdown') 'date': formatDay(day),
        if (widget.type == 'qr') 'url': url.text.trim(),
        if (widget.type == 'groups') ...{'groupBy': groupBy, 'groupValue': groupValue},
      }),
    );
  }

  @override
  Widget build(BuildContext context) => FDialog(
    animation: widget.animation,
    builder: (context, style) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(LatteSpace.xxl, LatteSpace.xxl, LatteSpace.xxl, LatteSpace.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Text(
            moduleNames[widget.type]!,
            style: display.copyWith(fontSize: LatteTextSize.title),
          ),
          if (widget.type == 'clock' || widget.type == 'analog')
            FCheckbox(
              label: Text(translations.board.showSeconds),
              description: Text(widget.type == 'clock' ? translations.board.clockHint : translations.board.analogHint),
              value: showSeconds,
              onChange: (value) => setState(() => showSeconds = value),
            )
          else if (widget.type == 'timer') ...[
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: FTextField(
                    control: FTextFieldControl.managed(controller: field),
                    label: Text(translations.board.timerMinutes),
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                Expanded(
                  child: FTextField(
                    control: FTextFieldControl.managed(controller: timerRemainder),
                    label: Text(translations.board.timerSeconds),
                    keyboardType: TextInputType.number,
                    onSubmit: (_) => submit(),
                  ),
                ),
              ],
            ),
            if (error != null) Text(error!, style: TextStyle(color: context.theme.colors.destructive)),
          ] else if (widget.type == 'voice')
            FSelect<String>(
              label: Text(translations.board.voice),
              items: {for (final level in voiceLabels.entries) level.value: level.key},
              control: FSelectControl.managed(initial: voice, onChange: (value) => setState(() => voice = value ?? voice)),
            )
          else if (widget.type == 'stopwatch' || widget.type == 'lesson')
            Text(
              widget.type == 'stopwatch' ? translations.board.stopwatchHint : translations.board.lessonHint,
              style: TextStyle(color: LattePalette.light.muted),
            )
          else if (widget.type == 'countdown') ...[
            FTextField(
              control: FTextFieldControl.managed(controller: field),
              label: Text(translations.board.countdownEvent),
              hint: translations.board.countdownEventHint,
              maxLength: 120,
            ),
            FDateField.calendar(
              label: Text(translations.board.countdownDate),
              selectionControl: FDateSelectionControl.managedSingle(
                initial: DateTime.utc(day.year, day.month, day.day),
                onChange: (value) {
                  if (value != null) {
                    day = DateTime(value.year, value.month, value.day);
                  }
                },
              ),
            ),
          ] else if (widget.type == 'qr') ...[
            if (widget.links.isNotEmpty)
              FSelect<String>(
                label: Text(translations.board.qrLink),
                items: {
                  translations.board.qrOther: '',
                  for (final Entry link in widget.links) link.title: link.id,
                },
                control: FSelectControl.managed(
                  initial: widget.links.where((link) => link.data['url'] == url.text).firstOrNull?.id ?? '',
                  onChange: (id) {
                    final Entry? link = widget.links.where((link) => link.id == id).firstOrNull;
                    if (link != null) {
                      setState(() {
                        url.text = link.data['url'] as String;
                        field.text = link.title;
                      });
                    }
                  },
                ),
              ),
            FTextField(
              control: FTextFieldControl.managed(controller: url),
              label: Text(translations.board.qrAddress),
              hint: 'https://',
              keyboardType: TextInputType.url,
              error: error == null ? null : Text(error!),
            ),
            FTextField(
              control: FTextFieldControl.managed(controller: field),
              label: Text(translations.board.qrCaption),
              maxLength: 120,
            ),
          ] else if (widget.type == 'groups') ...[
            FTextField.multiline(
              maxLength: 3000,
              control: FTextFieldControl.managed(controller: field),
              label: Text(translations.board.groupsRoster),
            ),
            FSelect<String>(
              label: Text(translations.board.groupBy),
              items: {translations.board.groupByCount: 'count', translations.board.groupBySize: 'size'},
              control: FSelectControl.managed(initial: groupBy, onChange: (value) => setState(() => groupBy = value ?? groupBy)),
            ),
            FTextField(
              control: FTextFieldControl.managed(controller: amount),
              label: Text(groupBy == 'size' ? translations.board.groupSize : translations.board.groupCount),
              keyboardType: TextInputType.number,
              error: error == null ? null : Text(error!),
            ),
          ] else
            FTextField.multiline(
              maxLength: 3000,
              control: FTextFieldControl.managed(controller: field),
              label: Text(switch (widget.type) {
                'draw' => translations.board.roster,
                'steps' => translations.board.stepsText,
                _ => translations.board.instructionText,
              }),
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
