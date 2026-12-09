import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';

/// Quiet feedback in the result list when a search has no matches.
class SearchResultMessage extends StatelessWidget {
  /// Creates an empty-result message that is announced when the search changes.
  const SearchResultMessage(this.message, {super.key});

  /// Explanation of the result for the current criteria.
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: LatteSpace.xs),
      child: Text(message, style: TextStyle(color: context.palette.muted)),
    ),
  );
}
