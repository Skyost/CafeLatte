part of 'entry_editor.dart';

/// Collapsible group of related controls. Draft values live in the parent editor.
class _EditorSection extends StatefulWidget {
  const _EditorSection({super.key, required this.title, required this.children, this.initiallyOpen = true});

  /// Heading shown even when the fields are collapsed.
  final String title;

  /// Inputs controlled by the parent form.
  final List<Widget> children;

  /// Whether this section starts expanded.
  final bool initiallyOpen;

  @override
  State<_EditorSection> createState() => _EditorSectionState();
}

class _EditorSectionState extends State<_EditorSection> {
  /// Only the presentation state changes when the section is closed.
  late bool open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        expanded: open,
        child: FTappable(
          onPress: () => setState(() => open = !open),
          // The chevron lines up with the icons of the sections that carry actions.
          child: SectionLabel(
            text: widget.title,
            trailing: SizedBox.square(dimension: 44, child: Icon(open ? FLucideIcons.chevronUp : FLucideIcons.chevronDown, size: 18)),
          ),
        ),
      ),
      if (open) ...widget.children,
    ],
  );
}
