import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// The sub-page frame: a nested header with a back arrow, and a scrolling body.
class SubPage extends StatelessWidget {
  /// Creates a sub-page.
  const SubPage({
    super.key,
    required this.title,
    required this.children,
    this.actions = const [],
  });

  /// Title shown in the header.
  final String title;

  /// Content of the scrolling body.
  final List<Widget> children;

  /// Header actions shown after the title.
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => FScaffold(
    header: FHeader.nested(
      style: headerStyle,
      title: Text(title),
      prefixes: [
        FHeaderAction.back(
          semanticsLabel: translations.common.back,
          onPress: () => Navigator.maybePop(context),
        ),
      ],
      suffixes: actions,
    ),
    child: ListView(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 32),
      children: children,
    ),
  );
}
