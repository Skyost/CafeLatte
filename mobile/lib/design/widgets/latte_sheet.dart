import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// The notebook's bottom sheet, with a named close control and room for scrollable content.
class LatteSheet extends StatelessWidget {
  /// Creates a sheet for the current route.
  const LatteSheet({super.key, required this.title, required this.icon, required this.children});

  /// Identifies the sheet for sighted and screen reader users.
  final String title;

  /// Pictogram beside the heading.
  final IconData icon;

  /// Content below the header, including any scrollable region.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _SheetSurface(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: LatteSpace.xl, vertical: LatteSpace.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle(
            text: title,
            icon: icon,
            trailing: IconAction(icon: FLucideIcons.x, label: translations.common.done, onPress: () => Navigator.pop(context)),
          ),
          const SizedBox(height: LatteSpace.sm),
          ...children,
        ],
      ),
    ),
  );
}

/// Compact sheet for choices that may wrap on small phones; its heading scrolls along with them.
class LatteActionSheet extends StatelessWidget {
  /// Creates a sheet headed by [title].
  const LatteActionSheet({super.key, required this.title, this.icon, required this.children});

  /// Identifies the sheet for sighted and screen reader users.
  final String title;

  /// Pictogram beside the heading.
  final IconData? icon;

  /// Choices and their explanations, evenly spaced.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _SheetSurface(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(LatteSpace.lg),
      // Choices stay close together on tablets.
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: LatteSpace.md,
            children: [
              CardTitle(text: title, icon: icon),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}

/// Opaque background and safe area shared by the notebook sheets.
class _SheetSurface extends StatelessWidget {
  const _SheetSurface({required this.child});

  /// The sheet contents, including their own padding.
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.palette.page,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(LatteRadius.xl)),
    ),
    child: SafeArea(
      top: false,
      child: child,
    ),
  );
}
