import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Displays the same grid or free composition in the editor and on the projector.
class BoardCanvas extends StatelessWidget {
  /// Allows dragging and resizing when [onPlace] is supplied.
  const BoardCanvas({super.key, required this.modules, required this.columns, required this.free, required this.builder, this.onPlace, this.onSelect, this.selected, this.snap = true});

  /// Modules in reading and stacking order.
  final List<BoardModule> modules;

  /// Columns in the structured layout.
  final int columns;

  /// Uses the saved rectangles when true.
  final bool free;

  /// Enables magnetic guides during pointer gestures.
  final bool snap;

  /// Supplies the interactive preview or projected content.
  final Widget Function(BoardModule) builder;

  /// Stores the new bounds during a gesture.
  final void Function(BoardModule, Json)? onPlace;

  /// Called as soon as a module is dragged.
  final ValueChanged<BoardModule>? onSelect;

  /// Module outlined above the others, with the handle that resizes it.
  final BoardModule? selected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (free) {
        // The editor shows the 16:9 proportions of the projection.
        final Size size = Size(box.maxWidth, box.hasBoundedHeight ? box.maxHeight : box.maxWidth * 9 / 16);
        return _FreeCanvas(size: size, modules: modules, builder: builder, onPlace: onPlace, onSelect: onSelect, selected: selected, snap: snap);
      }
      final List<BoardCell> cells = gridCells(modules, columns);
      final double unit = (box.maxWidth - 8 * (columns - 1)) / columns;
      final List<List<Widget>> rows = [];
      for (final (int index, BoardModule module) in modules.indexed) {
        final BoardCell cell = cells[index];
        if (cell.row == rows.length) {
          rows.add([]);
        }
        rows.last.add(
          SizedBox(
            key: ValueKey(module.id),
            width: unit * cell.span + 8 * (cell.span - 1),
            child: builder(module),
          ),
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: LatteSpace.sm,
        children: [
          for (final List<Widget> row in rows) Row(spacing: LatteSpace.sm, crossAxisAlignment: CrossAxisAlignment.start, children: row),
        ],
      );
    },
  );
}

/// Draws transient guides above all modules while the teacher arranges the board.
class _FreeCanvas extends StatefulWidget {
  const _FreeCanvas({required this.size, required this.modules, required this.builder, required this.snap, this.onPlace, this.onSelect, this.selected});
  final Size size;
  final List<BoardModule> modules;
  final Widget Function(BoardModule) builder;
  final void Function(BoardModule, Json)? onPlace;
  final ValueChanged<BoardModule>? onSelect;
  final BoardModule? selected;
  final bool snap;

  @override
  State<_FreeCanvas> createState() => _FreeCanvasState();
}

class _FreeCanvasState extends State<_FreeCanvas> {
  /// Only the currently dragged module contributes visible guides.
  BoardGuides guides = (x: null, y: null);

  void showGuides(BoardGuides next) {
    if (guides != next) {
      setState(() => guides = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Size size = widget.size;
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        children: [
          for (final BoardModule module in widget.modules) _placed(module, size, widget.onPlace == null ? widget.builder(module) : _handle(module, size, resize: false, child: widget.builder(module))),
          // Above its neighbours, so that the corner stays reachable under an overlapping module.
          if (widget.selected case final BoardModule module when widget.onPlace != null) ...[
            _placed(module, size, const _Outline()),
            _placed(
              module,
              size,
              Align(
                alignment: Alignment.bottomRight,
                child: _handle(module, size, resize: true, child: const _Corner()),
              ),
            ),
          ],
          if (widget.snap && widget.onPlace != null) ...[
            if (guides.x case final double x) Positioned(left: x * size.width / 1000, top: 0, bottom: 0, width: 1, child: const _Guide()),
            if (guides.y case final double y) Positioned(top: y * size.height / 1000, left: 0, right: 0, height: 1, child: const _Guide()),
          ],
        ],
      ),
    );
  }

  /// Scales a saved rectangle to the current board size.
  Widget _placed(BoardModule module, Size size, Widget child) {
    final Rect frame = boardFrame(module);
    return Positioned(
      left: frame.left * size.width / 1000,
      top: frame.top * size.height / 1000,
      width: frame.width * size.width / 1000,
      height: frame.height * size.height / 1000,
      child: child,
    );
  }

  /// Makes [child] move or resize [module].
  Widget _handle(BoardModule module, Size size, {required bool resize, required Widget child}) => _Handle(
    frame: boardFrame(module),
    canvas: size,
    resize: resize,
    snap: widget.snap,
    targets: () => alignmentTargets(widget.modules.where((other) => other.id != module.id).map(boardFrame)),
    onStart: () => widget.onSelect?.call(module),
    onGuides: showGuides,
    onChange: (value) => widget.onPlace!(module, value),
    child: child,
  );
}

/// Double line around the selected module, visible over a photograph and a pale card alike.
class _Outline extends StatelessWidget {
  const _Outline();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(LatteRadius.md),
        border: Border.all(color: LattePalette.light.roast, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(LatteRadius.md - 2),
            border: Border.all(color: LattePalette.light.page, width: 2),
          ),
        ),
      ),
    ),
  );
}

/// Resize grip, with a touch target larger than its drawing.
class _Corner extends StatelessWidget {
  const _Corner();

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 44,
    child: Align(
      alignment: Alignment.bottomRight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: LattePalette.light.roast,
          borderRadius: const BorderRadius.only(topLeft: Radius.circular(LatteRadius.md), bottomRight: Radius.circular(LatteRadius.md)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Icon(FLucideIcons.scaling, size: 16, color: LattePalette.light.page),
        ),
      ),
    ),
  );
}

/// High-contrast guide over both photographs and solid backgrounds.
class _Guide extends StatelessWidget {
  const _Guide();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: LattePalette.light.page,
        boxShadow: [BoxShadow(color: LattePalette.light.roast, spreadRadius: 1)],
      ),
    ),
  );
}

/// Touch surface that measures the gesture from its origin, independently of rebuilds.
class _Handle extends StatefulWidget {
  const _Handle({
    required this.frame,
    required this.canvas,
    required this.resize,
    required this.snap,
    required this.targets,
    required this.onStart,
    required this.onGuides,
    required this.onChange,
    required this.child,
  });

  /// What the finger grabs: a whole module, or its corner.
  final Widget child;

  /// Called when the finger starts moving.
  final VoidCallback onStart;
  final bool snap;
  final BoardTargets Function() targets;
  final ValueChanged<BoardGuides> onGuides;
  final Rect frame;
  final Size canvas;
  final bool resize;
  final ValueChanged<Json> onChange;

  @override
  State<_Handle> createState() => _HandleState();
}

class _HandleState extends State<_Handle> {
  /// Geometry and pointer location at the start of the gesture.
  Rect? start;
  Offset origin = Offset.zero;
  late BoardTargets targets;

  /// Clears the guides when the pointer leaves the board or the gesture is cancelled.
  void end() {
    start = null;
    widget.onGuides((x: null, y: null));
  }

  /// Offers directional adjustments to assistive technologies without dragging.
  void nudge(Offset delta) => widget.onChange(adjustFrame(widget.frame, delta, resize: widget.resize));

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.resize ? translations.board.resize : translations.board.move,
    onScrollLeft: () => nudge(const Offset(-10, 0)),
    onScrollRight: () => nudge(const Offset(10, 0)),
    onScrollUp: () => nudge(const Offset(0, -10)),
    onScrollDown: () => nudge(const Offset(0, 10)),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (event) {
        start = widget.frame;
        origin = event.globalPosition;
        targets = widget.targets();
        widget.onStart();
      },
      onPanUpdate: (event) {
        if (start case final frame?) {
          final Offset delta = event.globalPosition - origin;
          final Offset movement = Offset(delta.dx * 1000 / widget.canvas.width, delta.dy * 1000 / widget.canvas.height);
          if (widget.snap) {
            final BoardPlacement result = snapFrame(frame, movement, widget.canvas, targets, resize: widget.resize);
            widget.onChange(result.frame);
            widget.onGuides(result.guides);
          } else {
            widget.onChange(adjustFrame(frame, movement, resize: widget.resize));
          }
        }
      },
      onPanEnd: (_) => end(),
      onPanCancel: () {
        if (start case final frame?) {
          widget.onChange(adjustFrame(frame, Offset.zero, resize: false));
        }
        end();
      },
      child: widget.child,
    ),
  );
}
