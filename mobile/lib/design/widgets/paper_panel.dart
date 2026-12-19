import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:flutter/widgets.dart';

/// A bordered card holding a group of settings or content.
class PaperPanel extends StatelessWidget {
  /// Creates a panel around [child].
  const PaperPanel({
    super.key,
    required this.child,
    this.color,
    this.border,
    this.padding = const EdgeInsets.all(LatteSpace.xl),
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
      borderRadius: BorderRadius.circular(LatteRadius.lg),
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// A card of the settings: what it changes, then the controls themselves.
class SettingPanel extends StatelessWidget {
  /// Creates the card of the setting named [title].
  const SettingPanel({super.key, required this.title, this.hint, required this.children});

  /// Name of the setting.
  final String title;

  /// What the setting changes.
  final String? hint;

  /// Controls, stacked under the explanation.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => PaperPanel(
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: LatteSpace.md,
      children: [
        Column(
          crossAxisAlignment: .start,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: const TextStyle(fontWeight: LatteWeight.semibold)),
            ),
            if (hint case final String text) Text(text, style: TextStyle(color: context.palette.muted)),
          ],
        ),
        ...children,
      ],
    ),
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
    padding: const EdgeInsets.all(LatteSpace.xxl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: context.palette.roast, size: 26),
        const SizedBox(height: LatteSpace.md),
        CardTitle(text: title),
        const SizedBox(height: LatteSpace.sm),
        Text(text, style: TextStyle(color: context.palette.muted)),
      ],
    ),
  );
}

/// Inner panel containing one source's version of a conflicting entry.
class VersionPanel extends StatelessWidget {
  /// Keeps the source heading and its version contents on the same paper surface.
  const VersionPanel({super.key, required this.title, required this.children, this.padding = const EdgeInsets.all(LatteSpace.md)});

  /// Name of the source and, when needed, the field being compared.
  final String title;

  /// Values belonging to this version.
  final List<Widget> children;

  /// Insets within the version panel.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => PaperPanel(
    color: context.palette.paper,
    padding: padding,
    child: Column(
      crossAxisAlignment: .start,
      children: [
        Text(
          title,
          style: TextStyle(color: context.palette.espresso, fontWeight: .w700),
        ),
        ...children,
      ],
    ),
  );
}
