import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_document.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:material_ui/material_ui.dart' show Material, MaterialType, Theme, ThemeData;

/// Displays the notebook's Quill document with no editing affordances or focus.
class LessonText extends StatefulWidget {
  /// Pairs the plain fallback with the saved formatting operations.
  const LessonText({super.key, this.centered = false, required this.text, required this.ops});

  /// Center plain text on the projected board.
  final bool centered;

  /// Plain text remains authoritative when an older client has edited the lesson.
  final String text;

  /// Optional Quill delta of this content block.
  final List<dynamic>? ops;

  @override
  State<LessonText> createState() => _ReaderState();
}

/// Owns the read-only controller only for text with formatting.
class _ReaderState extends State<LessonText> {
  /// The controller is retained when a homework section is toggled.
  q.QuillController? _controller;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(LessonText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.ops != widget.ops) {
      _load();
    }
  }

  /// Use the same plain-text consistency check as the lesson editor.
  void _load() {
    _controller?.dispose();
    _controller = widget.ops?.whereType<Json>().any((op) => op['attributes'] != null) == true ? (lessonController({'content': widget.text, 'contentOps': widget.ops})..readOnly = true) : null;
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q.QuillController? controller = _controller;
    if (controller == null) {
      return Text(
        widget.text.trim(),
        textAlign: widget.centered ? TextAlign.center : TextAlign.start,
        style: TextStyle(color: context.palette.ink),
      );
    }
    return ExcludeFocus(
      child: IgnorePointer(
        child: Theme(
          data: ThemeData(fontFamily: sans, brightness: context.palette.brightness),
          child: Material(
            type: MaterialType.transparency,
            child: q.QuillEditor.basic(
              controller: controller,
              config: q.QuillEditorConfig(
                scrollable: false,
                showCursor: false,
                enableInteractiveSelection: false,
                customStyles: q.DefaultStyles(
                  paragraph: q.DefaultTextBlockStyle(
                    TextStyle(fontFamily: sans, fontSize: LatteTextSize.body, height: 1.35, color: context.palette.ink),
                    q.HorizontalSpacing.zero,
                    q.VerticalSpacing.zero,
                    q.VerticalSpacing.zero,
                    null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
