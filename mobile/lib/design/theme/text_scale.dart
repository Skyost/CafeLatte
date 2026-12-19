import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';

/// Room needed by enlarged text.
extension TextRoom on BuildContext {
  /// Grows [width] like running text.
  ///
  /// Android enlarges small text more than large text, so a width cannot be scaled as if it were a font size.
  double textWidth(double width) => width * MediaQuery.textScalerOf(this).scale(LatteTextSize.body) / LatteTextSize.body;
}
