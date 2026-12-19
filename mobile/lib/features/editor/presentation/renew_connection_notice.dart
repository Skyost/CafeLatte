import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Explains that PRONOTE must be reconnected, and offers to do it.
class RenewConnectionNotice extends StatelessWidget {
  /// Creates the notice. A null [onRenew] disables the button.
  const RenewConnectionNotice(this.message, {super.key, required this.onRenew});

  /// What waits for the connection.
  final String message;

  /// Opens the teacher portal.
  final VoidCallback? onRenew;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: LatteSpace.sm,
    children: [
      NotebookAlert(message, title: translations.common.pronoteReconnect, icon: FLucideIcons.triangleAlert),
      FButton(
        variant: .outline,
        prefix: const Icon(FLucideIcons.rotateCw),
        onPress: onRenew,
        child: Flexible(child: Text(translations.common.renewConnection, textAlign: .center)),
      ),
    ],
  );
}
