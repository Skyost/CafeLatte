import 'package:cafe_latte/core/network/api_exception.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Keep intentional validation and server messages, even when their French wording changes.
String message(Object error) => switch (error) {
  ApiException() => error.message,
  FormatException() => error.message,
  StateError() => error.message,
  _ => translations.common.unreachable,
};

/// A persistent message with its icon aligned to the first line of text.
class NotebookAlert extends StatelessWidget {
  /// Shows [message] with an optional [title] for a longer explanation.
  const NotebookAlert(this.message, {super.key, this.title, this.icon = FLucideIcons.circleAlert, this.variant = .primary});

  /// Explanation of the status.
  final String message;

  /// Short heading above the explanation.
  final String? title;

  /// Symbol identifying the status.
  final IconData icon;

  /// Color treatment of the message and icon.
  final FAlertVariant variant;

  @override
  Widget build(BuildContext context) {
    final FAlertStyle style = context.theme.alertStyles.resolve({variant, context.platformVariant});
    final TextStyle body = context.theme.typography.body.sm.copyWith(color: style.titleTextStyle.color);
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: style.decoration,
        child: Padding(
          padding: style.padding,
          child: Row(
            crossAxisAlignment: .start,
            spacing: LatteSpace.sm,
            children: [
              Padding(
                padding: const .only(top: 2),
                child: IconTheme(data: style.iconStyle, child: Icon(icon)),
              ),
              Flexible(
                child: Column(
                  crossAxisAlignment: .start,
                  spacing: 2,
                  children: [
                    if (title case final String heading) Text(heading, style: body.copyWith(fontWeight: .w600)),
                    Text(message, style: title == null ? body : style.subtitleTextStyle),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows a persistent error next to the action that failed.
class ErrorNotice extends NotebookAlert {
  /// Creates an error notice containing [message].
  const ErrorNotice(super.message, {super.key}) : super(icon: FLucideIcons.triangleAlert, variant: .destructive);
}

/// Shows a short message at the bottom of the screen.
void feedback(BuildContext context, String text) {
  showFToast(
    context: context,
    title: Text(text),
    alignment: FToastAlignment.bottomCenter,
  );
}

/// Announce a deletion with a button that brings the entry back.
void undoableFeedback(BuildContext context, String text, VoidCallback undo) {
  showFToast(
    context: context,
    title: Text(text),
    alignment: FToastAlignment.bottomCenter,
    duration: const Duration(seconds: 8),
    suffixBuilder: (context, entry) => FButton(
      variant: FButtonVariant.outline,
      size: FButtonSizeVariant.sm,
      mainAxisSize: MainAxisSize.min,
      onPress: () {
        entry.dismiss();
        undo();
      },
      child: Text(translations.common.undo),
    ),
  );
}
