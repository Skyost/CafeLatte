import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:forui/forui.dart';

/// Parse the opaque RGB colors shared with the web notebook.
Color? lessonColor(Object? value) {
  if (value is! String || !value.startsWith('#') || value.length != 7) {
    return null;
  }
  final int? rgb = int.tryParse(value.substring(1), radix: 16);
  return rgb == null ? null : Color(0xff000000 | rgb);
}

/// Adjust contrast in the editor only. The saved ink and highlight remain unchanged.
TextStyle lessonPaintStyle(LattePalette palette, q.Attribute<Object?> attribute) {
  final Color? color = lessonColor(attribute.value);
  if (color == null) {
    return const TextStyle();
  }
  final bool dark = palette.brightness == Brightness.dark;
  if (attribute.key == q.Attribute.color.key) {
    return TextStyle(color: dark ? Color.lerp(color, const Color(0xffffffff), .45) : color);
  }
  if (attribute.key == q.Attribute.background.key) {
    return TextStyle(backgroundColor: dark ? Color.lerp(palette.page, color, .22) : color);
  }
  return const TextStyle();
}

/// Returns a web-compatible color, an empty string for reset, or null on dismissal.
Future<String?> chooseLessonColor(BuildContext context, {required bool highlight, required Color? current}) => showFSheet<String>(
  context: context,
  side: FLayout.btt,
  mainAxisMaxRatio: .9,
  builder: (context) => _ColorSheet(highlight: highlight, current: current),
);

/// Common swatches and an optional RGB mixer for precise colors.
class _ColorSheet extends StatefulWidget {
  const _ColorSheet({required this.highlight, required this.current});

  /// Whether this choice changes the background of selected text.
  final bool highlight;

  /// Uniform color of the current selection, if any.
  final Color? current;

  @override
  State<_ColorSheet> createState() => _ColorSheetState();
}

/// Holds custom channel values until the teacher confirms the choice.
class _ColorSheetState extends State<_ColorSheet> {
  /// Start with the existing color or the default indicated by the toolbar.
  late final List<int> _channels = [
    for (final shift in [16, 8, 0]) ((widget.current ?? defaultLessonColor(widget.highlight)).toARGB32() >> shift) & 255,
  ];

  /// Reveal the mixer only on demand so the common choices stay compact.
  bool _custom = false;

  /// The companion and web notebook both store lowercase six-digit RGB values.
  String _hex(Color color) => '#${color.toARGB32().toRadixString(16).substring(2)}';

  @override
  Widget build(BuildContext context) {
    final List<(String, int, int)> pairs = [
      (translations.editor.shades.brown, 0x79472c, 0xf1d8bc),
      (translations.editor.shades.red, 0xb33435, 0xffc7c3),
      (translations.editor.shades.orange, 0xb14d13, 0xffd49e),
      (translations.editor.shades.yellow, 0x876007, 0xffe985),
      (translations.editor.shades.green, 0x327044, 0xc2ebbd),
      (translations.editor.shades.teal, 0x116865, 0xabe8e2),
      (translations.editor.shades.blue, 0x235cad, 0xbddcff),
      (translations.editor.shades.purple, 0x7145a1, 0xddccff),
      (translations.editor.shades.pink, 0xa3326b, 0xffc6e0),
      (translations.editor.shades.grey, 0x505967, 0xdce1ea),
    ];
    final Color mixed = Color.fromARGB(255, _channels[0], _channels[1], _channels[2]);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.page,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(LatteRadius.xl)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(LatteSpace.lg),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: LatteSpace.sm,
                children: [
                  Text(widget.highlight ? translations.editor.highlight : translations.editor.textColor, style: display.copyWith(fontSize: LatteTextSize.title)),
                  if (!_custom) ...[
                    for (final row in [pairs.take(5), pairs.skip(5)])
                      Row(
                        spacing: LatteSpace.xs,
                        children: [
                          for (final (label, ink, fill) in row)
                            Expanded(
                              child: _Swatch(
                                label: label,
                                color: Color(0xff000000 | (widget.highlight ? fill : ink)),
                                current: widget.current,
                                onChoose: (color) => Navigator.pop(context, _hex(color)),
                              ),
                            ),
                        ],
                      ),
                    FButton(
                      variant: FButtonVariant.outline,
                      prefix: const Icon(FLucideIcons.palette),
                      onPress: () => setState(() => _custom = true),
                      child: Text(translations.editor.customColor),
                    ),
                    FButton(
                      variant: FButtonVariant.ghost,
                      prefix: const Icon(FLucideIcons.removeFormatting),
                      onPress: () => Navigator.pop(context, ''),
                      child: Text(widget.highlight ? translations.editor.noHighlight : translations.editor.defaultColor),
                    ),
                  ] else ...[
                    Row(
                      spacing: LatteSpace.sm,
                      children: [
                        Expanded(
                          child: Container(
                            height: LatteSpace.xxxl,
                            decoration: BoxDecoration(
                              color: mixed,
                              border: Border.all(color: context.palette.line),
                              borderRadius: BorderRadius.circular(LatteRadius.md),
                            ),
                          ),
                        ),
                        Text(_hex(mixed).toUpperCase()),
                      ],
                    ),
                    for (final (index, label) in [translations.editor.shades.red, translations.editor.shades.green, translations.editor.shades.blue].indexed)
                      FSlider(
                        label: Text('$label  ${_channels[index]}'),
                        semanticValueFormatterCallback: (value) => (value * 255).round().toString(),
                        control: .managedContinuous(
                          initial: FSliderValue(max: _channels[index] / 255),
                          onChange: (value) => setState(() => _channels[index] = (value.max * 255).round()),
                        ),
                      ),
                    FButton(onPress: () => Navigator.pop(context, _hex(mixed)), child: Text(translations.editor.choose)),
                    FButton(variant: FButtonVariant.ghost, onPress: () => setState(() => _custom = false), child: Text(translations.common.back)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fallback shade shown by the toolbar before a color is selected.
Color defaultLessonColor(bool highlight) => highlight ? const Color(0xffffe985) : const Color(0xff235cad);

/// Accessible color sample, with a check mark for the selected value.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.label, required this.color, required this.current, required this.onChoose});

  /// Localized color name.
  final String label;

  /// Opaque sample displayed on this button.
  final Color color;

  /// Previously selected color.
  final Color? current;

  /// Commits the chosen color and closes the sheet.
  final ValueChanged<Color> onChoose;

  @override
  Widget build(BuildContext context) => FButton.icon(
    variant: FButtonVariant.ghost,
    semanticsLabel: label,
    selected: current == color,
    onPress: () => onChoose(color),
    child: Container(
      height: LatteSpace.xxxl,
      width: LatteSpace.xxxl,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(LatteRadius.md)),
      child: current == color ? Icon(FLucideIcons.check, color: color.computeLuminance() > .4 ? LattePalette.light.ink : LattePalette.light.page) : null,
    ),
  );
}
