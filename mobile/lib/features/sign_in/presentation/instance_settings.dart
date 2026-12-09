import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/navigation_tile.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Opens the device's instance setting from sign-in or account preferences.
class InstanceSetting extends ConsumerWidget {
  /// Creates the server setting.
  const InstanceSetting({super.key, this.enabled = true});

  /// Prevent changing the destination while requesting a sign-in code.
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String origin = ref.watch(
      workspaceProvider.select((w) => w.preferredInstance),
    );
    return NavigationTile(
      icon: FLucideIcons.server,
      title: translations.signIn.serverSetting,
      subtitle: origin,
      onPress: enabled
          ? () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const _InstancePage()),
            )
          : null,
    );
  }
}

class _InstancePage extends ConsumerStatefulWidget {
  const _InstancePage();

  @override
  ConsumerState<_InstancePage> createState() => _InstancePageState();
}

class _InstancePageState extends ConsumerState<_InstancePage> {
  late final address = TextEditingController(
    text: ref.read(workspaceProvider).preferredInstance,
  );
  String? error;

  @override
  void dispose() {
    address.dispose();
    super.dispose();
  }

  void save() {
    try {
      ref.read(workspaceProvider).setPreferredInstance(address.text);
      Navigator.pop(context);
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: translations.signIn.serverSetting,
    children: [
      PaperPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FTextField(
              control: FTextFieldControl.managed(controller: address),
              label: Text(translations.signIn.serverAddress),
              description: ValueListenableBuilder(
                valueListenable: address,
                builder: (context, value, _) => Text(
                  value.text.trimLeft().toLowerCase().startsWith('http://') ? translations.signIn.httpWarning : translations.signIn.serverHint,
                ),
              ),
              error: error == null ? null : Text(error!),
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              onSubmit: (_) => save(),
            ),
            const SizedBox(height: LatteSpace.xl),
            FButton(onPress: save, prefix: const Icon(FLucideIcons.check), child: Text(translations.common.save)),
            const SizedBox(height: LatteSpace.sm),
            FButton(
              variant: FButtonVariant.ghost,
              onPress: () => setState(() {
                address.text = defaultInstance;
                error = null;
              }),
              child: Text(translations.signIn.resetServer),
            ),
          ],
        ),
      ),
    ],
  );
}
