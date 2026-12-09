import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Keeps a service's status and the actions available to the teacher in one card.
class ServicePanel extends StatelessWidget {
  /// Creates a panel with an optional [message] and its [actions].
  const ServicePanel({
    super.key,
    required this.title,
    required this.icon,
    this.children = const [],
    this.message,
    this.actions = const [],
  });

  /// Name of the service or operation.
  final String title;

  /// Symbol displayed next to the heading.
  final IconData icon;

  /// Service-specific information and controls shown before the status message.
  final List<Widget> children;

  /// Current status announced when it changes.
  final String? message;

  /// Actions shown below the message, disabled when their callback is null.
  final List<({String label, VoidCallback? onPress})> actions;

  @override
  Widget build(BuildContext context) => PaperPanel(
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        CardTitle(text: title, icon: icon),
        const SizedBox(height: LatteSpace.md),
        ...children,
        if (message case final String text) ...[
          const SizedBox(height: LatteSpace.sm),
          Semantics(
            liveRegion: true,
            child: Text(text, style: TextStyle(color: context.palette.muted)),
          ),
        ],
        for (final action in actions) ...[
          const SizedBox(height: LatteSpace.sm),
          FButton(
            variant: .outline,
            onPress: action.onPress,
            child: Flexible(child: Text(action.label, textAlign: .center)),
          ),
        ],
      ],
    ),
  );
}
