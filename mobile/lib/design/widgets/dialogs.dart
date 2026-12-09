import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// A dialog with a serif title, a body and right-aligned actions.
Future<T?> showLatteDialog<T>(
  BuildContext context, {
  required String title,
  Widget? body,
  required List<Widget> Function(BuildContext context) actions,
  EdgeInsets padding = const EdgeInsets.fromLTRB(LatteSpace.xxl, LatteSpace.xxl, LatteSpace.xxl, LatteSpace.xl),
}) => showFDialog<T>(
  context: context,
  builder: (context, style, animation) => FDialog(
    animation: animation,
    constraints: const BoxConstraints(minWidth: 280, maxWidth: 560),
    builder: (context, style) => Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: display.copyWith(fontSize: LatteTextSize.title)),
          if (body != null) ...[const SizedBox(height: LatteSpace.lg), Flexible(child: SingleChildScrollView(child: body))],
          const SizedBox(height: LatteSpace.xl),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: actions(context),
          ),
        ],
      ),
    ),
  ),
);

/// Asks before an irreversible action; resolves to true when confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? text,
  required String confirm,
  bool destructive = true,
}) async =>
    await showLatteDialog<bool>(
      context,
      title: title,
      body: text == null ? null : Text(text),
      actions: (context) => [
        FButton(
          variant: FButtonVariant.outline,
          mainAxisSize: MainAxisSize.min,
          onPress: () => Navigator.pop(context, false),
          child: Text(translations.common.cancel),
        ),
        FButton(
          variant: destructive ? FButtonVariant.destructive : FButtonVariant.primary,
          mainAxisSize: MainAxisSize.min,
          onPress: () => Navigator.pop(context, true),
          child: Text(confirm),
        ),
      ],
    ) ==
    true;
