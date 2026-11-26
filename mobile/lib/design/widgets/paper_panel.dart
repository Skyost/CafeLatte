import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';

/// A bordered card holding a group of settings or content.
class PaperPanel extends StatelessWidget {
  /// Creates a panel around [child].
  const PaperPanel({
    super.key,
    required this.child,
    this.color = cream,
    this.border = edge,
    this.padding = const EdgeInsets.all(18),
  });

  /// Panel content.
  final Widget child;

  /// Background color.
  final Color color;

  /// Border color.
  final Color border;

  /// Space between the border and the content.
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(padding: padding, child: child),
  );
}
