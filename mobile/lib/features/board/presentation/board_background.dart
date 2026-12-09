import 'dart:ui' show ImageFilter;

import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/board/data/board_photo.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

/// Draws the chosen background behind the class screen.
class BoardBackground extends StatefulWidget {
  /// Creates a background around [child].
  const BoardBackground({
    super.key,
    required this.source,
    required this.origin,
    required this.child,
    this.expand = true,
    this.fit = BoxFit.cover,
  });

  /// Background identifier.
  final String source;

  /// Server address used to fetch photos, empty for the local notebook.
  final String origin;

  /// Fill the projection, or fit the preview to its contents.
  final bool expand;

  /// How the daily photo fits the full background surface.
  final BoxFit fit;

  /// Screen content.
  final Widget child;
  @override
  State<BoardBackground> createState() => _BoardBackgroundState();
}

class _BoardBackgroundState extends State<BoardBackground> {
  String? key;
  Future<BoardPhoto>? photo;
  @override
  Widget build(BuildContext context) {
    final DateTime today = DateUtils.dateOnly(clock.now());
    final String next = '${widget.origin}/${widget.source}/$today';
    if (key != next) {
      key = next;
      photo = ['bing', 'nasa', 'met', 'cleveland'].contains(widget.source) ? fetchBoardPhoto(widget.source, widget.origin) : null;
    }
    return ColoredBox(
      color: widget.source == 'slate' ? boardSlate : boardGreen,
      child: FutureBuilder<BoardPhoto>(
        key: ValueKey(key),
        future: photo,
        builder: (context, snapshot) => Stack(
          fit: StackFit.passthrough,
          children: [
            if (snapshot.hasData)
              Positioned.fill(
                child: BoardPhotoSurface(
                  image: NetworkImage(snapshot.data!.url),
                  fit: widget.fit,
                  // Artworks get a lighter veil than photos.
                  tint: ['met', 'cleveland'].contains(widget.source) ? const Color(0x2e203930) : const Color(0x66203930),
                ),
              ),
            Column(
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.expand) Expanded(child: widget.child) else widget.child,
                if (snapshot.hasData || snapshot.hasError) Center(child: BoardCaption(snapshot.data?.credit ?? translations.board.photoFallback)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Paints a single daily image across the viewport, extending it into soft margins when it is shown whole.
class BoardPhotoSurface extends StatelessWidget {
  /// Creates the photo surface beneath the modules.
  const BoardPhotoSurface({super.key, required this.image, required this.fit, required this.tint});

  /// Both layers reuse the same decoded image.
  final ImageProvider image;

  /// Whether to crop or show the entire image.
  final BoxFit fit;

  /// Overlay that keeps headings legible.
  final Color tint;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (fit == BoxFit.contain)
        ClipRect(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 16, sigmaY: 16, tileMode: TileMode.clamp),
            child: Image(
              image: image,
              fit: BoxFit.cover,
              color: const Color(0x73000000),
              colorBlendMode: BlendMode.srcATop,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
      Image(
        image: image,
        fit: fit,
        color: tint,
        colorBlendMode: BlendMode.darken,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    ],
  );
}

/// A neutral high-contrast caption on a plain or illustrated board.
class BoardCaption extends StatelessWidget {
  /// Creates a caption for a photo credit or a placement hint.
  const BoardCaption(this.text, {super.key});

  /// Text displayed over the board.
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: boardCaption, borderRadius: BorderRadius.circular(LatteRadius.xs)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: LatteSpace.sm, vertical: LatteSpace.xs),
      child: Text(
        text,
        style: const TextStyle(color: boardCaptionInk, fontSize: LatteTextSize.xs),
      ),
    ),
  );
}
