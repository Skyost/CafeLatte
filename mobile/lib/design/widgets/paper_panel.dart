import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';

/// A bordered card holding a group of settings or content.
class PaperPanel extends StatelessWidget {
  /// Creates a panel around [child].
  const PaperPanel({
    super.key,
    required this.child,
    this.color,
    this.border,
    this.padding = const EdgeInsets.all(18),
  });

  /// Panel content.
  final Widget child;

  /// Background color, the card surface of the palette by default.
  final Color? color;

  /// Border color, the card edge of the palette by default.
  final Color? border;

  /// Space between the border and the content.
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color ?? context.palette.cream,
      border: Border.all(color: border ?? context.palette.edge),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(padding: padding, child: child),
  );
}
