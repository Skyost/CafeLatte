import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:vector_graphics/vector_graphics.dart';

/// The Café Latte signature.
class LatteBrand extends StatelessWidget {
  /// Creates the signature at the given [width].
  const LatteBrand({super.key, required this.width, this.inverse = false});

  /// Signature width; its height follows the logo's proportions.
  final double width;

  /// Whether to draw the light version, for dark backgrounds.
  final bool inverse;

  @override
  Widget build(BuildContext context) => VectorGraphic(
    loader: inverse ? const AssetBytesLoader('assets/brand/cafe-latte-inverse.svg') : const AssetBytesLoader('assets/brand/cafe-latte-signature.svg'),
    width: width,
    height: width * 144 / 586,
    alignment: Alignment.centerLeft,
    semanticsLabel: translations.common.appName,
  );
}
