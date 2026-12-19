import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// One secondary command of a notebook view, disabled without a callback.
typedef MenuCommand = ({IconData icon, String label, VoidCallback? onPress});

/// The overflow menu holding the secondary commands of a notebook view.
class CommandMenu extends StatelessWidget {
  /// Creates the menu of [commands], opened by an icon named [label].
  const CommandMenu({super.key, required this.label, required this.commands});

  /// Spoken name of the menu.
  final String label;

  /// Commands, in order.
  final List<MenuCommand> commands;

  @override
  Widget build(BuildContext context) => FPopoverMenu.tiles(
    menuAnchor: .topEnd,
    childAnchor: .bottomEnd,
    menuBuilder: (_, controller, _) => [
      FTileGroup(
        children: [
          for (final command in commands)
            FTile(
              prefix: Icon(command.icon),
              title: Text(command.label, maxLines: 4, overflow: .visible),
              enabled: command.onPress != null,
              onPress: command.onPress == null
                  ? null
                  : () async {
                      await controller.hide();
                      if (context.mounted) {
                        command.onPress?.call();
                      }
                    },
            ),
        ],
      ),
    ],
    builder: (_, controller, _) => IconAction(icon: FLucideIcons.ellipsis, label: label, onPress: controller.toggle),
  );
}
