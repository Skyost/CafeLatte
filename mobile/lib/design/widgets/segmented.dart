import 'package:cafe_latte/design/theme/app_theme.dart';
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
    this.expand = false,
    this.wrapLabels = false,
    this.minimumChoiceWidth,
  });

  /// Choices, each with its label.
  final Map<T, String> values;

  /// Current choice.
  final T? value;

  /// Called with the choice the user presses.
  final ValueChanged<T> onChanged;

  /// Spoken name of the group of choices.
  final String? label;

  /// Shares the whole width between the choices instead of fitting their labels.
  final bool expand;

  /// Uses narrower insets and lets long choices wrap when space is limited.
  final bool wrapLabels;

  /// Smallest unscaled width for a choice before the control becomes a select.
  final double? minimumChoiceWidth;

  @override
  Widget build(BuildContext context) {
    final Widget segments = Semantics(
      label: label,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.palette.foam,
          border: Border.all(color: context.palette.line),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              for (final MapEntry(:key, value: text) in values.entries)
                Flexible(
                  fit: expand ? FlexFit.tight : FlexFit.loose,
                  child: FTappable(
                    selected: key == value,
                    semanticsInMutuallyExclusiveGroup: true,
                    semanticsChecked: key == value,
                    onPress: () => onChanged(key),
                    builder: (context, states, _) => AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      constraints: const BoxConstraints(minHeight: 36),
                      padding: EdgeInsets.symmetric(horizontal: wrapLabels ? 8 : 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        // In the evening palette, the card tone would sink into the track; the milk tone keeps the choice visible.
                        color: key == value ? (context.palette.brightness == Brightness.dark ? context.palette.latte : context.palette.page) : null,
                        borderRadius: BorderRadius.circular(6),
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
                      child: Text(
                        text,
                        maxLines: wrapLabels ? null : 1,
                        overflow: wrapLabels ? TextOverflow.visible : TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: key == value ? context.palette.espresso : context.palette.muted,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final double? width = minimumChoiceWidth;
    if (width == null) {
      return segments;
    }
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < values.length * MediaQuery.textScalerOf(context).scale(width)) {
          return Semantics(
            label: label,
            child: FSelect<T>(
              items: {for (final entry in values.entries) entry.value: entry.key},
              control: FSelectControl.lifted(
                value: value,
                onChange: (choice) {
                  if (choice != null) {
                    onChanged(choice);
                  }
                },
              ),
            ),
          );
        }
        return segments;
      },
    );
  }
}
