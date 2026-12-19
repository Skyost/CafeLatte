import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// A dialog with a title, an optional body, then the choice to cancel or confirm.
class LatteDialog extends StatelessWidget {
  /// Creates a dialog. A null [onConfirm] disables the confirmation.
  const LatteDialog({
    super.key,
    required this.animation,
    required this.title,
    this.body,
    required this.confirm,
    required this.onConfirm,
    this.destructive = false,
  });

  /// Opening animation, given by [showFDialog].
  final Animation<double> animation;

  /// Title of the dialog.
  final String title;

  /// Explanation or fields, which scroll when they do not fit.
  final Widget? body;

  /// Text of the confirmation.
  final String confirm;

  /// Called when the teacher confirms.
  final VoidCallback? onConfirm;

  /// Whether confirming loses something.
  final bool destructive;

  @override
  Widget build(BuildContext context) => FDialog(
    animation: animation,
    constraints: const BoxConstraints(minWidth: 280, maxWidth: 560),
    builder: (context, style) => Padding(
      padding: const EdgeInsets.fromLTRB(LatteSpace.xxl, LatteSpace.xxl, LatteSpace.xxl, LatteSpace.xl),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          CardTitle(text: title),
          if (body case final Widget body) ...[const SizedBox(height: LatteSpace.lg), Flexible(child: SingleChildScrollView(child: body))],
          const SizedBox(height: LatteSpace.xl),
          Wrap(
            alignment: .end,
            spacing: LatteSpace.sm,
            runSpacing: LatteSpace.sm,
            children: [
              FButton(
                variant: .outline,
                mainAxisSize: .min,
                onPress: () => Navigator.pop(context),
                child: Text(translations.common.cancel),
              ),
              FButton(
                variant: destructive ? .destructive : .primary,
                mainAxisSize: .min,
                onPress: onConfirm,
                child: Text(confirm),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Asks to confirm an action, and returns whether it was confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? text,
  required String confirm,
  bool destructive = true,
}) async =>
    await showFDialog<bool>(
      context: context,
      builder: (context, style, animation) => LatteDialog(
        animation: animation,
        title: title,
        body: text == null ? null : Text(text),
        confirm: confirm,
        onConfirm: () => Navigator.pop(context, true),
        destructive: destructive,
      ),
    ) ==
    true;
