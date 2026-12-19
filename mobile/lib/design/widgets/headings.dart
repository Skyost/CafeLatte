import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';

/// A page title, like the ones heading each section of the web notebook.
class PageTitle extends StatelessWidget {
  /// Creates a page title with an optional [subtitle].
  const PageTitle({super.key, required this.text, this.subtitle});

  /// Title text.
  final String text;

  /// Line shown under the title.
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: LatteSpace.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: display.copyWith(fontSize: LatteTextSize.page, letterSpacing: -1)),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: LatteSpace.xs),
            child: Text(subtitle!, style: TextStyle(color: context.palette.muted)),
          ),
      ],
    ),
  );
}

/// A card's title: a bare icon beside the serif title, as on the web cards.
class CardTitle extends StatelessWidget {
  /// Creates a card title.
  const CardTitle({super.key, required this.text, this.icon, this.trailing});

  /// Title text.
  final String text;

  /// Icon shown before the title.
  final IconData? icon;

  /// Widget aligned at the end of the row, such as an action.
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (icon != null) ...[
        Icon(icon, size: 20, color: context.palette.espresso),
        const SizedBox(width: LatteSpace.md),
      ],
      Expanded(
        child: Text(
          text,
          style: display.copyWith(fontSize: LatteTextSize.title, color: context.palette.espresso),
        ),
      ),
      ?trailing,
    ],
  );
}

/// The name of a service in the day list, followed by a hairline.
class ServiceHeading extends StatelessWidget {
  /// Creates a service heading.
  const ServiceHeading({super.key, required this.text, this.first = false});

  /// Service name.
  final String text;

  /// Whether this heading opens the list, which removes its top spacing.
  final bool first;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: EdgeInsets.only(top: first ? 0 : LatteSpace.xl, bottom: LatteSpace.sm, left: 2),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth),
              child: Text(
                text,
                style: TextStyle(
                  fontFamily: serif,
                  fontSize: LatteTextSize.body,
                  color: context.palette.crema,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: LatteSpace.md),
                child: SizedBox(height: 1, child: ColoredBox(color: context.palette.line)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A section heading inside a form, with the same height whether or not it carries actions.
class SectionLabel extends StatelessWidget {
  /// Creates a form section heading.
  const SectionLabel({super.key, required this.text, this.trailing});

  /// Heading text.
  final String text;

  /// Actions of the section, or the chevron that folds it.
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: LatteSpace.lg, bottom: LatteSpace.xs),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: CardTitle(text: text, trailing: trailing),
    ),
  );
}
