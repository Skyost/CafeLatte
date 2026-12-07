import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Select a notebook record by its stable identifier, including records with identical names.
class CourseSelect extends StatelessWidget {
  /// Creates a labelled picker with an optional empty selection.
  const CourseSelect({super.key, required this.label, required this.empty, required this.rows, required this.value, required this.onChanged});

  /// Label shown above the picker.
  final String label;

  /// Display name of the empty selection.
  final String empty;

  /// Selected notebook item ID.
  final String value;

  /// Records available for selection.
  final List<Entry> rows;

  /// Receives the ID or an empty string when clearing a selection.
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => FSelect<String>.rich(
    key: ValueKey(value),
    label: Text(label),
    format: (id) => rows.where((e) => e.id == id).firstOrNull?.title ?? empty,
    control: FSelectControl.managed(initial: rows.any((e) => e.id == value) ? value : '', onChange: (v) => onChanged(v ?? '')),
    children: [
      FSelectItem(title: Text(empty), value: ''),
      for (final e in rows) FSelectItem(title: Text(e.title), value: e.id),
    ],
  );
}
