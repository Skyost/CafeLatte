import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Displays the same grid or free composition in the editor and on the projector.
class BoardCanvas extends StatelessWidget {
  /// Allows dragging and resizing when [onPlace] is supplied.
  const BoardCanvas({super.key, required this.modules, required this.columns, required this.free, required this.builder, this.onPlace});

  /// Modules in reading and stacking order.
  final List<Json> modules;

  /// Columns in the structured layout.
  final int columns;

  /// Uses the saved rectangles when true.
  final bool free;

  /// Supplies the interactive preview or projected content.
  final Widget Function(Json) builder;

  /// Stores the new bounds during a gesture.
  final void Function(Json, Json)? onPlace;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (free) {
        // The editor shows the 16:9 proportions of the projection.
        final Size size = Size(box.maxWidth, box.hasBoundedHeight ? box.maxHeight : box.maxWidth * 9 / 16);
        return SizedBox.fromSize(
          size: size,
          child: Stack(
            children: [
              for (final Json module in modules) _placed(module, size),
            ],
          ),
        );
      }
      final List<BoardCell> cells = gridCells(modules, columns);
      final double unit = (box.maxWidth - 8 * (columns - 1)) / columns;
      final List<List<Widget>> rows = [];
      for (final (int index, Json module) in modules.indexed) {
        final BoardCell cell = cells[index];
        if (cell.row == rows.length) {
          rows.add([]);
        }
        rows.last.add(
          SizedBox(
            key: ValueKey(module['id']),
            width: unit * cell.span + 8 * (cell.span - 1),
            child: builder(module),
          ),
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          for (final List<Widget> row in rows) Row(spacing: 8, crossAxisAlignment: CrossAxisAlignment.start, children: row),
        ],
      );
    },
  );

  /// Scales a saved rectangle to the current board size.
  Widget _placed(Json module, Size size) {
    final Rect frame = boardFrame(module);
    return Positioned(
      key: ValueKey(module['id']),
      left: frame.left * size.width / 1000,
      top: frame.top * size.height / 1000,
      width: frame.width * size.width / 1000,
      height: frame.height * size.height / 1000,
      child: Stack(
        fit: StackFit.expand,
        children: [
          builder(module),
          if (onPlace case final place?)
            for (final bool resize in [false, true])
              Align(
                alignment: resize ? Alignment.bottomRight : Alignment.topLeft,
                child: _Handle(frame: frame, canvas: size, resize: resize, onChange: (value) => place(module, value)),
              ),
        ],
      ),
    );
  }
}

/// Touch handle that measures the gesture from its origin, independently of rebuilds.
class _Handle extends StatefulWidget {
  const _Handle({required this.frame, required this.canvas, required this.resize, required this.onChange});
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
      },
      onPanUpdate: (event) {
        if (start case final frame?) {
          final Offset delta = event.globalPosition - origin;
          widget.onChange(adjustFrame(frame, Offset(delta.dx * 1000 / widget.canvas.width, delta.dy * 1000 / widget.canvas.height), resize: widget.resize));
        }
      },
      onPanEnd: (_) => start = null,
      onPanCancel: () {
        if (start case final frame?) {
          widget.onChange(adjustFrame(frame, Offset.zero, resize: false));
        }
        start = null;
      },
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: LattePalette.light.page,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: LattePalette.light.line),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(widget.resize ? FLucideIcons.scaling : FLucideIcons.move, size: 15, color: LattePalette.light.roast),
          ),
        ),
      ),
    ),
  );
}
