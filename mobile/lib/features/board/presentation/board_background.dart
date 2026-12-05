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
  });

  /// Background identifier.
  final String source;

  /// Server address used to fetch photos, empty for the local notebook.
  final String origin;

  /// Fill the projection, or fit the preview to its contents.
  final bool expand;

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
    final next = '${widget.origin}/${widget.source}/$today';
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
                child: Image.network(
                  snapshot.data!.url,
                  fit: BoxFit.cover,
                  // Artworks get a lighter veil than photos.
                  color: ['met', 'cleveland'].contains(widget.source) ? const Color(0x2e203930) : const Color(0x66203930),
                  colorBlendMode: BlendMode.darken,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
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

/// A neutral high-contrast caption on a plain or illustrated board.
class BoardCaption extends StatelessWidget {
  /// Creates a caption for a photo credit or a placement hint.
  const BoardCaption(this.text, {super.key});

  /// Text displayed over the board.
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: boardCaption, borderRadius: BorderRadius.circular(5)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(text, style: const TextStyle(color: boardCaptionInk, fontSize: 12)),
    ),
  );
}
