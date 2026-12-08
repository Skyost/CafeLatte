import 'package:flutter/widgets.dart';

/// Reveals the invalid field, including its explanation, after a failed submit.
bool validateNotebookForm(GlobalKey<FormState> form, {FocusNode? focus}) {
  final Set<FormFieldState<Object?>> invalid = form.currentState!.validateGranularly();
  if (invalid.isEmpty) {
    return true;
  }
  focus?.requestFocus();
  final FormFieldState<Object?> field = invalid.first;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (field.mounted) {
      Scrollable.ensureVisible(field.context, alignment: .15);
    }
  });
  return false;
}
