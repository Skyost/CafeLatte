import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// The main action of a page, kept in reach at its foot while the content scrolls.
class FooterAction extends StatelessWidget {
  /// Creates an action named [label]. A null [onPress] disables it.
  const FooterAction({super.key, required this.label, required this.icon, required this.onPress});

  /// Creates the action that saves a form.
  FooterAction.save({super.key, required this.onPress}) : label = translations.common.save, icon = FLucideIcons.check;

  /// Text of the button.
  final String label;

  /// Icon shown before the text.
  final IconData icon;

  /// Called when the button is pressed.
  final VoidCallback? onPress;

  /// Room a page needs above the keyboard to keep both its fields and this action.
  static const double _roomWithKeyboard = 320;

  @override
  Widget build(BuildContext context) {
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // In landscape, the keyboard leaves room for the fields only: the action then waits behind it.
    final bool raised = MediaQuery.sizeOf(context).height - keyboard >= _roomWithKeyboard;
    return Padding(
      padding: EdgeInsets.only(bottom: raised ? keyboard : 0),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: LatteSpace.lg, vertical: LatteSpace.sm),
          child: FButton(
            onPress: onPress,
            prefix: Icon(icon),
            child: Flexible(child: Text(label, textAlign: .center)),
          ),
        ),
      ),
    );
  }
}
