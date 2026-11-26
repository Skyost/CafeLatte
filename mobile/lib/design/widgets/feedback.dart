import 'package:cafe_latte/core/network/api_exception.dart';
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
