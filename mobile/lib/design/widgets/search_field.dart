import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// A field that filters a list, marked with a magnifying glass.
class SearchField extends StatelessWidget {
  /// Creates a search field.
  const SearchField({super.key, required this.control, this.label, this.hint, this.autofocus = false});

  /// Holds the text typed by the teacher.
  final FTextFieldControl control;

  /// Text shown above the field.
  final String? label;

  /// Text shown inside the empty field.
  final String? hint;

  /// Whether the keyboard opens with the page.
  final bool autofocus;

  @override
  Widget build(BuildContext context) => FTextField(
    control: control,
    label: switch (label) {
      final String text => Text(text),
      null => null,
    },
    hint: hint,
    autofocus: autofocus,
    textInputAction: .search,
    prefixBuilder: (context, style, variants) => Padding(
      padding: const EdgeInsetsDirectional.only(start: LatteSpace.md),
      child: Icon(FLucideIcons.search, size: 18, color: context.palette.muted),
    ),
  );
}
