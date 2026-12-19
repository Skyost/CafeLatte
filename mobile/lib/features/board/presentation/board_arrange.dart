import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/board/presentation/board_background.dart';
import 'package:cafe_latte/features/board/presentation/board_canvas.dart';
import 'package:cafe_latte/features/board/presentation/board_page.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Arranges the modules of a free screen on the whole display, turned to landscape on a phone.
///
/// The page changes the modules in place and returns the layout once the teacher has finished.
class BoardArrange extends StatefulWidget {
  /// Arranges [modules] over the background of [layout].
  const BoardArrange({super.key, required this.layout, required this.modules, required this.origin});

  /// Appearance and arrangement of the screen.
  final BoardLayout layout;

  /// Modules in reading and stacking order.
  final List<BoardModule> modules;

  /// Origin of the synchronization server, used to load daily images.
  final String origin;

  @override
  State<BoardArrange> createState() => _BoardArrangeState();
}

class _BoardArrangeState extends State<BoardArrange> {
  late BoardLayout layout = widget.layout;

  /// Module moved by the buttons and showing its resize handle.
  late BoardModule selected = widget.modules.first;

  /// Whether this page turned the phone, to give its orientations back on leaving.
  bool turned = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!turned && MediaQuery.sizeOf(context).shortestSide < 600) {
      turned = true;
      SystemChrome.setPreferredOrientations([.landscapeLeft, .landscapeRight]);
    }
  }

  @override
  void dispose() {
    if (turned) {
      SystemChrome.setPreferredOrientations([]);
    }
    super.dispose();
  }

  /// Moves or resizes the selected module by a twentieth of the board.
  void nudge(Offset direction, {required bool resize}) => setState(() => selected['frame'] = adjustFrame(boardFrame(selected), direction * 50, resize: resize));

  /// Every way to leave returns the layout, since the modules have already moved.
  void finish() => Navigator.pop(context, layout);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) {
        finish();
      }
    },
    child: FScaffold(
      childPad: false,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(LatteSpace.md),
          child: LayoutBuilder(
            builder: (context, box) {
              final Widget board = Center(
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(LatteRadius.lg),
                    child: BoardBackground(
                      source: layout.background,
                      fit: layout.backgroundFit,
                      origin: widget.origin,
                      child: BoardCanvas(
                        modules: widget.modules,
                        columns: layout.columns,
                        free: true,
                        snap: layout.snap,
                        selected: selected,
                        onSelect: (module) => setState(() => selected = module),
                        onPlace: (module, frame) => setState(() => module['frame'] = frame),
                        builder: (module) => BoardModuleChip(
                          module: module,
                          cardOpacity: layout.cardOpacity,
                          showModuleTitles: layout.showModuleTitles,
                          onPress: () => setState(() => selected = module),
                        ),
                      ),
                    ),
                  ),
                ),
              );
              final Widget controls = SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: .stretch,
                  spacing: LatteSpace.md,
                  children: [
                    FButton(onPress: finish, prefix: const Icon(FLucideIcons.check), child: Text(translations.common.done)),
                    Semantics(
                      liveRegion: true,
                      child: Text(moduleNames[selected.type] ?? translations.board.module, style: const TextStyle(fontWeight: LatteWeight.semibold)),
                    ),
                    _Nudges(
                      label: translations.board.position,
                      actions: [
                        (icon: FLucideIcons.arrowLeft, label: translations.board.toLeft, onPress: () => nudge(const Offset(-1, 0), resize: false)),
                        (icon: FLucideIcons.arrowRight, label: translations.board.toRight, onPress: () => nudge(const Offset(1, 0), resize: false)),
                        (icon: FLucideIcons.arrowUp, label: translations.board.toTop, onPress: () => nudge(const Offset(0, -1), resize: false)),
                        (icon: FLucideIcons.arrowDown, label: translations.board.toBottom, onPress: () => nudge(const Offset(0, 1), resize: false)),
                      ],
                    ),
                    _Nudges(
                      label: translations.board.size,
                      actions: [
                        (icon: FLucideIcons.foldHorizontal, label: translations.board.narrower, onPress: () => nudge(const Offset(-1, 0), resize: true)),
                        (icon: FLucideIcons.unfoldHorizontal, label: translations.board.wider, onPress: () => nudge(const Offset(1, 0), resize: true)),
                        (icon: FLucideIcons.foldVertical, label: translations.board.shorter, onPress: () => nudge(const Offset(0, -1), resize: true)),
                        (icon: FLucideIcons.unfoldVertical, label: translations.board.taller, onPress: () => nudge(const Offset(0, 1), resize: true)),
                      ],
                    ),
                    FCheckbox(
                      label: Text(translations.board.snap),
                      value: layout.snap,
                      onChange: (snap) => setState(() => layout = layout.copyWith(snap: snap)),
                    ),
                  ],
                ),
              );
              return box.maxWidth > box.maxHeight
                  ? Row(
                      crossAxisAlignment: .stretch,
                      spacing: LatteSpace.lg,
                      children: [
                        Expanded(child: board),
                        SizedBox(width: 188, child: controls),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: .stretch,
                      spacing: LatteSpace.lg,
                      children: [
                        board,
                        Expanded(child: controls),
                      ],
                    );
            },
          ),
        ),
      ),
    ),
  );
}

/// Four buttons acting on one property of the selected module.
class _Nudges extends StatelessWidget {
  const _Nudges({required this.label, required this.actions});

  /// Property changed by the buttons.
  final String label;

  /// Buttons, with their spoken names.
  final List<({IconData icon, String label, VoidCallback onPress})> actions;

  @override
  Widget build(BuildContext context) => FLabel(
    layout: .vertical,
    label: Text(label),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.page,
        border: Border.all(color: context.palette.line),
        borderRadius: BorderRadius.circular(LatteRadius.md),
      ),
      child: Row(
        mainAxisAlignment: .spaceAround,
        children: [for (final action in actions) IconAction(icon: action.icon, label: action.label, onPress: action.onPress)],
      ),
    ),
  );
}
