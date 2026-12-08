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
      color: color ?? context.palette.page,
      border: Border.all(color: border ?? context.palette.line),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// A card explaining an empty collection and how to add its first item.
class EmptyPanel extends StatelessWidget {
  /// Creates an empty state with an [icon], a [title] and guidance in [text].
  const EmptyPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
  });

  /// Icon identifying the collection.
  final IconData icon;

  /// Heading of the empty collection.
  final String title;

  /// Guidance shown below the heading.
  final String text;

  @override
  Widget build(BuildContext context) => PaperPanel(
    padding: const EdgeInsets.all(22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: context.palette.roast, size: 26),
        const SizedBox(height: 12),
        Text(title, style: display.copyWith(fontSize: 22)),
        const SizedBox(height: 6),
        Text(text, style: TextStyle(color: context.palette.muted)),
      ],
    ),
  );
}
