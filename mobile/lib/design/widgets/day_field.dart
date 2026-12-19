import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// A day picked in a calendar. The calendar works on UTC dates, the app on local ones.
class DayField extends StatelessWidget {
  /// Creates a field labelled [label], opened on [value].
  const DayField({super.key, required this.label, required this.value, required this.onChanged, this.hint, this.description, this.onCleared});

  /// Name of the date.
  final String label;

  /// Day shown when the field appears, or null for none.
  final DateTime? value;

  /// Called with the chosen day, at midnight.
  final ValueChanged<DateTime> onChanged;

  /// Invitation shown while no day is chosen.
  final String? hint;

  /// Explanation shown under the label.
  final String? description;

  /// Removes the day, or null when one is always needed.
  final VoidCallback? onCleared;

  @override
  Widget build(BuildContext context) => FDateField.calendar(
    label: Text(label),
    hint: hint,
    description: description == null ? null : Text(description!),
    clearable: onCleared != null,
    selectionControl: FDateSelectionControl.managedSingle(
      initial: value == null ? null : DateTime.utc(value!.year, value!.month, value!.day),
      onChange: (day) => day == null ? onCleared?.call() : onChanged(DateTime(day.year, day.month, day.day)),
    ),
  );
}
