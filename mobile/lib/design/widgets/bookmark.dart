import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';

/// The caramel bookmark ribbon that marks the chosen day, as on the web agenda.
class Bookmark extends StatelessWidget {
  /// Creates a ribbon of the given size.
  const Bookmark({super.key, this.width = 10, this.height = 20});

  /// Ribbon width.
  final double width;

  /// Ribbon height, including its notch.
  final double height;
  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: const _BookmarkClipper(),
    child: SizedBox(
      width: width,
      height: height,
      child: ColoredBox(color: context.palette.caramel),
    ),
  );
}

class _BookmarkClipper extends CustomClipper<Path> {
  const _BookmarkClipper();
  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(size.width / 2, size.height * 0.75)
    ..lineTo(0, size.height)
    ..close();
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
