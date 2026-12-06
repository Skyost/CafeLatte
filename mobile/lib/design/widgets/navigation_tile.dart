import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// A full-width link to a notebook screen or sheet, usable alone or in a tile group.
class NavigationTile extends StatelessWidget with FTileMixin {
  /// Creates a link with an optional second line of context.
  const NavigationTile({super.key, required this.icon, required this.title, required this.onPress, this.subtitle});

  /// Identifies the destination beside its name.
  final IconData icon;

  /// Names the destination or action.
  final String title;

  /// Describes the current state when the title alone is insufficient.
  final String? subtitle;

  /// Opens the destination, or disables the link while it is unavailable.
  final VoidCallback? onPress;

  @override
  Widget build(BuildContext context) => FTile(
    prefix: Icon(icon, color: context.palette.roast),
    title: Text(title, softWrap: true, overflow: TextOverflow.visible),
    subtitle: subtitle == null ? null : Text(subtitle!, softWrap: true, overflow: TextOverflow.visible),
    suffix: const Icon(FLucideIcons.chevronRight),
    enabled: onPress != null,
    onPress: onPress,
  );
}
