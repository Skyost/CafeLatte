import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/latte_sheet.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// What to do with unsaved changes when leaving an editor.
enum ExitChoice {
  /// Save, then leave.
  save,

  /// Leave without saving.
  discard,
}

/// Asks what to do with unsaved changes. Dismissing the sheet returns null and leaves the draft open.
Future<ExitChoice?> askExit(BuildContext context) {
  FocusScope.of(context).unfocus();
  return showFSheet<ExitChoice>(
    context: context,
    side: .btt,
    mainAxisMaxRatio: .9,
    builder: (_) => const _ExitSheet(),
  );
}

/// Explicit alternatives to losing unfinished work.
class _ExitSheet extends StatelessWidget {
  const _ExitSheet();

  @override
  Widget build(BuildContext context) => LatteActionSheet(
    title: translations.editor.leaveTitle,
    children: [
      FButton(
        onPress: () => Navigator.pop(context, ExitChoice.save),
        child: Flexible(child: Text(translations.common.save)),
      ),
      FButton(
        variant: .outline,
        onPress: () => Navigator.pop(context),
        child: Flexible(child: Text(translations.editor.continueEditing, textAlign: .center)),
      ),
      FButton(
        variant: .ghost,
        onPress: () => Navigator.pop(context, ExitChoice.discard),
        child: Flexible(
          child: Text(
            translations.editor.discard,
            textAlign: .center,
            style: TextStyle(color: context.palette.danger),
          ),
        ),
      ),
    ],
  );
}
