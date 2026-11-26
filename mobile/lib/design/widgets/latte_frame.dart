import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// The ForUI frame around every route: the theme and the notifications area.
class LatteFrame extends StatelessWidget {
  /// Creates the frame around the navigator [child].
  const LatteFrame({super.key, required this.child});

  /// Navigator built by the application.
  final Widget? child;

  @override
  Widget build(BuildContext context) => FTheme(
    data: latteTheme,
    platform: defaultTargetPlatform == TargetPlatform.iOS ? FPlatformVariant.iOS : FPlatformVariant.android,
    child: FToaster(child: child ?? const SizedBox.shrink()),
  );
}
