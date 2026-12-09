import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Keeps the current tab’s creation button within reach while its content scrolls.
class NotebookTabBody extends StatelessWidget {
  /// Creates a notebook tab with a fixed creation action.
  const NotebookTabBody({super.key, required this.child, required this.addLabel, required this.onAdd, this.addIcon = FLucideIcons.plus});

  /// Content displayed behind the button.
  final Widget child;

  /// Visible label describing what will be created.
  final String addLabel;

  /// Icon beside the label.
  final IconData addIcon;

  /// Opens the creation form for this tab.
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: child),
      PositionedDirectional(
        end: 4,
        bottom: 16,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(LatteRadius.md),
            boxShadow: [BoxShadow(color: context.palette.shadow.withValues(alpha: 0.2), blurRadius: 14, offset: const Offset(0, 5))],
          ),
          child: FButton(mainAxisSize: MainAxisSize.min, onPress: onAdd, prefix: Icon(addIcon), child: Text(addLabel)),
        ),
      ),
    ],
  );
}
