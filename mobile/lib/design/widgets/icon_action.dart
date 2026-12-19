import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// An icon-only action with a spoken and long-press label.
class IconAction extends StatelessWidget {
  /// Creates an icon action.
  const IconAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPress,
    this.color,
    this.variant = FButtonVariant.ghost,
  });

  /// Icon shown in the button.
  final IconData icon;

  /// Spoken label, also shown on long press.
  final String label;

  /// Called when the button is pressed; null disables it.
  final VoidCallback? onPress;

  /// Icon color, defaulting to the theme's.
  final Color? color;

  /// Use an opaque variant for an action floating above scrollable content.
  final FButtonVariant variant;
  @override
  Widget build(BuildContext context) => FTooltip(
    tipBuilder: (context, _) => Text(label),
    child: FButton.icon(
      variant: variant,
      semanticsLabel: label,
      onPress: onPress,
      child: Icon(icon, color: color),
    ),
  );
}

/// The bin that deletes an entry, red wherever it appears.
class DeleteAction extends StatelessWidget {
  /// Creates a delete action.
  const DeleteAction({super.key, required this.label, required this.onPress});

  /// Spoken label, also shown on long press.
  final String label;

  /// Called when the button is pressed; null disables it.
  final VoidCallback? onPress;

  @override
  Widget build(BuildContext context) => IconAction(icon: FLucideIcons.trash2, label: label, color: context.palette.danger, onPress: onPress);
}
