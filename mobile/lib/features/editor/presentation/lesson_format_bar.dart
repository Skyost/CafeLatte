import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_color_sheet.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:forui/forui.dart';

/// Icon, localized label and Quill attribute for a formatting choice.
typedef _Choice = (IconData, String, q.Attribute<Object?>);

/// Editing controls shared by the agenda and the reusable lesson library.
class LessonFormatBar extends StatelessWidget {
  /// Edits the active selection of [controller].
  const LessonFormatBar({super.key, required this.controller});

  /// Live selection, formatting and edit history for this content block.
  final q.QuillController controller;

  /// Remove character styles even from a mixed selection, retaining lists and alignment.
  void _clear() {
    final Iterable<q.Style> styles = controller.selection.isCollapsed ? [controller.getSelectionStyle()] : controller.getAllSelectionStyles();
    final Map<String, q.Attribute<Object?>> marks = {
      for (final style in styles)
        for (final attr in style.values)
          if (attr.isInline && attr.value != null) attr.key: attr,
    };
    for (final q.Attribute<Object?> attr in marks.values) {
      controller.formatSelection(q.Attribute.clone(attr, null));
    }
  }

  /// A dismissed sheet leaves the selection and the document untouched.
  Future<void> _paint(BuildContext context, q.Attribute<String?> attribute, Color? current) async {
    final String? result = await chooseLessonColor(context, highlight: attribute == q.Attribute.background, current: current);
    if (context.mounted && result != null && !controller.readOnly) {
      controller.formatSelection(q.Attribute.clone(attribute, result.isEmpty ? null : result));
    }
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Color.lerp(context.palette.page, context.palette.foam, .48),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(LatteRadius.md)),
      border: Border(bottom: BorderSide(color: context.palette.line)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(LatteSpace.xs),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final q.Style style = controller.getSelectionStyle();
          final List<Widget> tools = [
            _FormatMenu(
              label: translations.editor.paragraphStyle,
              enabled: !style.containsKey(q.Attribute.list.key),
              style: style,
              apply: controller.formatSelection,
              options: [
                (FLucideIcons.pilcrow, translations.editor.paragraph, q.Attribute.header),
                (FLucideIcons.heading1, translations.editor.title, q.Attribute.h1),
                (FLucideIcons.heading2, translations.editor.heading, q.Attribute.h2),
                (FLucideIcons.heading3, translations.editor.subtitle, q.Attribute.h3),
              ],
            ),
            for (final (icon, label, mark) in <_Choice>[
              (FLucideIcons.bold, translations.editor.bold, q.Attribute.bold),
              (FLucideIcons.italic, translations.editor.italic, q.Attribute.italic),
              (FLucideIcons.underline, translations.editor.underline, q.Attribute.underline),
              (FLucideIcons.strikethrough, translations.editor.strike, q.Attribute.strikeThrough),
              (FLucideIcons.superscript, translations.editor.superscript, q.Attribute.superscript),
              (FLucideIcons.subscript, translations.editor.subscript, q.Attribute.subscript),
            ])
              _toggle(style, icon, label, mark),
            for (final (icon, label, mark) in [
              (FLucideIcons.type, translations.editor.textColor, q.Attribute.color),
              (FLucideIcons.highlighter, translations.editor.highlight, q.Attribute.background),
            ])
              _Tool(
                icon: icon,
                label: label,
                sample: lessonColor(style.attributes[mark.key]?.value) ?? defaultLessonColor(mark == q.Attribute.background),
                onPress: () => _paint(context, mark, lessonColor(style.attributes[mark.key]?.value)),
              ),
            _toggle(style, FLucideIcons.list, translations.editor.bulletList, q.Attribute.ul),
            _toggle(style, FLucideIcons.listOrdered, translations.editor.numberedList, q.Attribute.ol),
            _FormatMenu(
              label: translations.editor.align,
              style: style,
              apply: controller.formatSelection,
              options: [
                (FLucideIcons.textAlignStart, translations.editor.alignLeft, q.Attribute.align),
                (FLucideIcons.textAlignCenter, translations.editor.alignCenter, q.Attribute.centerAlignment),
                (FLucideIcons.textAlignEnd, translations.editor.alignRight, q.Attribute.rightAlignment),
                (FLucideIcons.textAlignJustify, translations.editor.alignJustify, q.Attribute.justifyAlignment),
              ],
            ),
            _Tool(icon: FLucideIcons.removeFormatting, label: translations.editor.clearStyles, onPress: _clear),
            _Tool(icon: FLucideIcons.undo2, label: translations.editor.undoStyle, onPress: controller.hasUndo ? controller.undo : null),
            _Tool(icon: FLucideIcons.redo2, label: translations.editor.redoStyle, onPress: controller.hasRedo ? controller.redo : null),
          ];
          return _FormatRows(tools: tools);
        },
      ),
    ),
  );

  /// List and heading attributes are mutually exclusive in the notebook's document format.
  Widget _toggle(q.Style style, IconData icon, String label, q.Attribute<Object?> mark) {
    final bool active = style.attributes[mark.key]?.value == mark.value;
    final bool disabled = mark.key == q.Attribute.list.key && style.containsKey(q.Attribute.header.key);
    return _Tool(
      icon: icon,
      label: label,
      active: active,
      onPress: disabled ? null : () => controller.formatSelection(active ? q.Attribute.clone(mark, null) : mark),
    );
  }
}

/// Keep the same toolbar open while Quill updates the active selection.
class _FormatRows extends StatefulWidget {
  /// Arrange the controls in their reading order.
  const _FormatRows({required this.tools});

  /// Paragraph, emphasis, scripts, colors, lists, alignment, history.
  final List<Widget> tools;

  @override
  State<_FormatRows> createState() => _FormatRowsState();
}

/// Extra tools are disclosed independently for each editable block.
class _FormatRowsState extends State<_FormatRows> {
  /// Whether this block's secondary tools are visible on narrow screens.
  bool _expanded = false;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final double width = constraints.maxWidth;
      final List<Widget> tools = widget.tools;
      final bool wide = width >= tools.length * 40;
      // Preserve touch targets in a deeply inset editor on a small phone.
      final int columns = wide
          ? tools.length
          : width >= 8 * 32 + 2
          ? 8
          : 6;
      final List<int> breaks = wide
          ? [0, tools.length]
          : [
              0,
              columns - 1,
              if (_expanded) ...[if (columns == 6) 9, tools.length],
            ];
      return Column(
        children: [
          for (int i = 1; i < breaks.length; i++)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: columns * 48),
              child: Row(
                children: [
                  for (int j = breaks[i - 1]; j < breaks[i]; j++) ...[
                    if (j != breaks[i - 1] && const {1, 5, 7, 9, 12}.contains(j)) Container(height: LatteSpace.lg, width: 1, color: context.palette.controlBorder),
                    Expanded(child: SizedBox(height: 40, child: tools[j])),
                  ],
                  if (!wide && i == 1)
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: Semantics(
                          expanded: _expanded,
                          child: _Tool(
                            icon: _expanded ? FLucideIcons.chevronUp : FLucideIcons.chevronDown,
                            label: _expanded ? translations.editor.lessTools : translations.editor.moreTools,
                            active: _expanded,
                            onPress: () => setState(() => _expanded = !_expanded),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

/// One mutually exclusive set of paragraph formats, with the current value on the button.
class _FormatMenu extends StatelessWidget {
  const _FormatMenu({required this.label, required this.style, required this.apply, required this.options, this.enabled = true});

  /// Tooltip and spoken description of the menu.
  final String label;

  /// Formatting common to the selected text.
  final q.Style style;

  /// Applies the chosen paragraph attribute to the editor.
  final ValueChanged<q.Attribute<Object?>> apply;

  /// The first choice removes the attribute.
  final List<_Choice> options;

  /// Whether this block accepts the available formats.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final _Choice current = options.firstWhere((item) => item.$3.value == style.attributes[item.$3.key]?.value, orElse: () => options.first);
    return FPopoverMenu.tiles(
      semanticsLabel: label,
      menuAnchor: AlignmentDirectional.topStart,
      childAnchor: AlignmentDirectional.bottomStart,
      menuBuilder: (_, menu, _) => [
        FTileGroup(
          children: [
            for (final (icon, name, attribute) in options)
              FTile(
                prefix: Icon(icon),
                title: Text(name),
                suffix: attribute == current.$3 ? const Icon(FLucideIcons.check) : null,
                onPress: () async {
                  await menu.hide();
                  if (context.mounted) {
                    apply(attribute);
                  }
                },
              ),
          ],
        ),
      ],
      builder: (_, menu, _) => _Tool(label: label, icon: current.$1, active: current != options.first, onPress: enabled ? menu.toggle : null),
    );
  }
}

/// An accessible compact button, optionally showing the current text or highlight color.
class _Tool extends StatelessWidget {
  const _Tool({required this.label, required this.icon, required this.onPress, this.active = false, this.sample});

  /// Short name announced to assistive technology and shown by a long press.
  final String label;

  /// Glyph corresponding to the same action on the web.
  final IconData icon;

  /// Null disables this action.
  final VoidCallback? onPress;

  /// Whether the selection carries this style.
  final bool active;

  /// Current shade, for the two color selectors.
  final Color? sample;

  @override
  Widget build(BuildContext context) => FTooltip(
    tipBuilder: (context, _) => Text(label),
    child: FButton.icon(
      variant: active ? FButtonVariant.secondary : FButtonVariant.ghost,
      size: FButtonSizeVariant.xs,
      semanticsLabel: label,
      selected: active,
      onPress: onPress,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          if (sample != null) Container(margin: const EdgeInsets.only(top: 2), height: 3, width: 16, color: sample),
        ],
      ),
    ),
  );
}
