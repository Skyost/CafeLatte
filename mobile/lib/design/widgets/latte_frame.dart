import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show Theme;

/// ForUI theme of the daytime palette.
final FThemeData _lightTheme = LattePalette.light.theme;

/// ForUI theme of the evening palette.
final FThemeData _darkTheme = LattePalette.dark.theme;

/// The ForUI frame around every route: the theme and the notifications area.
///
/// The palette follows the brightness the application resolved from the theme chosen on this device.
class LatteFrame extends StatelessWidget {
  /// Creates the frame around the navigator [child].
  const LatteFrame({super.key, required this.child});

  /// Navigator built by the application.
  final Widget? child;

  @override
  Widget build(BuildContext context) => FTheme(
    data: Theme.of(context).brightness == Brightness.dark ? _darkTheme : _lightTheme,
    platform: defaultTargetPlatform == TargetPlatform.iOS ? FPlatformVariant.iOS : FPlatformVariant.android,
    child: FToaster(child: child ?? const SizedBox.shrink()),
  );
}
