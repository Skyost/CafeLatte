import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/theme/text_scale.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// The web's segmented control: a pale track holding a lighter, raised choice.
class Segmented<T> extends StatelessWidget {
  /// Creates a segmented control.
  const Segmented({
    super.key,
    required this.values,
    required this.value,
    required this.onChanged,
    this.label,
    this.icons = const {},
    this.expand = false,
    this.fitLabels = false,
    this.wrapLabels = false,
    this.minimumChoiceWidth,
  });

  /// Choices, each with its label.
  final Map<T, String> values;

  /// Decorative icons for named choices that have a visual counterpart.
  final Map<T, IconData> icons;

  /// Current choice.
  final T? value;

  /// Called with the choice the user presses.
  final ValueChanged<T> onChanged;

  /// Spoken name of the group of choices.
  final String? label;

  /// Shares the whole width between the choices instead of fitting their labels.
  final bool expand;

  /// Distribute the spare width after giving each label room for its whole word.
  final bool fitLabels;

  /// Uses narrower insets and lets long choices wrap when space is limited.
  final bool wrapLabels;

  /// Smallest unscaled width for a choice before the choices stack, one per row.
  final double? minimumChoiceWidth;

  @override
  Widget build(BuildContext context) {
    final double horizontalPadding = icons.isNotEmpty || fitLabels ? 4 : (wrapLabels ? 8 : 14);
    final List<Widget> choices = [
      for (final MapEntry(:key, value: text) in values.entries)
        FTappable(
          selected: key == value,
          semanticsInMutuallyExclusiveGroup: true,
          semanticsChecked: key == value,
          onPress: () => onChanged(key),
          builder: (context, states, _) => AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minHeight: 36),
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              // In the evening palette, the card tone would sink into the track; the milk tone keeps the choice visible.
              color: key == value ? (context.palette.brightness == Brightness.dark ? context.palette.latte : context.palette.page) : null,
              borderRadius: BorderRadius.circular(LatteRadius.sm),
              boxShadow: key == value
                  ? [
                      BoxShadow(
                        color: context.palette.shadow.withValues(alpha: 0.15),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: _ChoiceLabel(text: text, icon: icons[key], selected: key == value, wrap: wrapLabels),
          ),
        ),
    ];
    // Shared width gives equal choices; otherwise each choice keeps its label's width, so icons do not force a wrap.
    final Widget row = !fitLabels && (expand || icons.isEmpty)
        ? Row(
            mainAxisSize: expand ? .max : .min,
            children: [
              for (final Widget choice in choices)
                if (expand) Expanded(child: choice) else Flexible(child: choice),
            ],
          )
        : Table(
            defaultColumnWidth: fitLabels ? const IntrinsicColumnWidth(flex: 1) : const IntrinsicColumnWidth(),
            defaultVerticalAlignment: .intrinsicHeight,
            children: [TableRow(children: choices)],
          );
    // Icons need more room than a short label, so they always get a minimum width.
    final double? minimumWidth = minimumChoiceWidth ?? (icons.isEmpty ? null : 88);
    return Semantics(
      label: label,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.palette.foam,
          border: Border.all(color: context.palette.line),
          borderRadius: BorderRadius.circular(LatteRadius.md),
        ),
        child: Padding(
          padding: const .all(3),
          child: minimumWidth == null
              ? row
              : LayoutBuilder(
                  // With enlarged type or a narrow screen, each choice gets a full row, as on the web.
                  builder: (context, box) => box.maxWidth < values.length * context.textWidth(minimumWidth) ? Column(mainAxisSize: .min, crossAxisAlignment: .stretch, children: choices) : row,
                ),
        ),
      ),
    );
  }
}

class _ChoiceLabel extends StatelessWidget {
  const _ChoiceLabel({required this.text, required this.icon, required this.selected, required this.wrap});

  final String text;
  final IconData? icon;
  final bool selected;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final Color color = selected ? context.palette.espresso : context.palette.muted;
    final Text label = Text(
      text,
      maxLines: wrap ? null : 1,
      overflow: wrap ? TextOverflow.visible : TextOverflow.ellipsis,
      textAlign: .center,
      style: TextStyle(fontWeight: .w600, color: color),
    );
    if (icon == null) {
      return label;
    }
    return Row(
      mainAxisSize: .min,
      mainAxisAlignment: .center,
      spacing: LatteSpace.xs,
      children: [
        Icon(icon, size: 16, color: color),
        Flexible(child: label),
      ],
    );
  }
}
