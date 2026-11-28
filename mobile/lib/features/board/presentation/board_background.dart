import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/board/data/board_photo.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:material_ui/material_ui.dart';

/// Draws the chosen background behind the class screen.
class BoardBackground extends StatefulWidget {
  /// Creates a background around [child].
  const BoardBackground({
    super.key,
    required this.source,
    required this.origin,
    required this.child,
  });

  /// Background identifier.
  final String source;

  /// Server address used to fetch photos, empty for the local notebook.
  final String origin;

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
    final DateTime today = DateUtils.dateOnly(DateTime.now());
    final next = '${widget.origin}/${widget.source}/$today';
    if (key != next) {
      key = next;
      photo = ['bing', 'nasa'].contains(widget.source) ? fetchBoardPhoto(widget.source, widget.origin) : null;
    }
    return ColoredBox(
      color: widget.source == 'slate' ? const Color(0xff344454) : chalkboard,
      child: FutureBuilder<BoardPhoto>(
        key: ValueKey(key),
        future: photo,
        builder: (context, snapshot) => Stack(
          fit: StackFit.expand,
          children: [
            if (snapshot.hasData)
              Image.network(
                snapshot.data!.url,
                fit: BoxFit.cover,
                color: const Color(0x66203930),
                colorBlendMode: BlendMode.darken,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            Column(
              children: [
                Expanded(child: widget.child),
                if (snapshot.hasData || snapshot.hasError)
                  ColoredBox(
                    color: chalkboard,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        snapshot.data?.credit ?? translations.board.photoFallback,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: LattePalette.light.cream, fontSize: 12),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
