import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

/// The server used for the next sign-in, edited in place in the settings, the account and the sign-in form.
class InstanceSetting extends ConsumerStatefulWidget {
  /// Creates the server setting, followed by the [children] that depend on it.
  const InstanceSetting({super.key, this.enabled = true, this.children = const []});

  /// Prevent changing the destination while requesting a sign-in code.
  final bool enabled;

  /// Actions on the saved server.
  final List<Widget> children;

  @override
  ConsumerState<InstanceSetting> createState() => InstanceSettingState();
}

/// Lets the sign-in form commit an address the teacher typed without saving it.
class InstanceSettingState extends ConsumerState<InstanceSetting> {
  late final TextEditingController _address = TextEditingController(text: ref.read(workspaceProvider).preferredInstance);

  /// Refused address and its reason, shown until the address changes.
  ({String address, String reason})? _refused;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  /// Saves the typed address, or returns the reason why it cannot be used.
  String? save() {
    String? problem;
    try {
      final Workspace workspace = ref.read(workspaceProvider)..setPreferredInstance(_address.text);
      _address.text = workspace.preferredInstance;
    } on FormatException catch (e) {
      problem = e.message;
    }
    setState(() => _refused = problem == null ? null : (address: _address.text, reason: problem));
    return problem;
  }

  @override
  Widget build(BuildContext context) {
    final String saved = ref.watch(workspaceProvider.select((w) => w.preferredInstance));
    return ValueListenableBuilder(
      valueListenable: _address,
      builder: (context, value, _) {
        final String? error = _refused?.address == value.text ? _refused?.reason : null;
        final bool edited = value.text.trim() != saved;
        return SettingPanel(
          title: translations.signIn.serverSetting,
          hint: translations.signIn.serverHint,
          children: [
            FTextField(
              control: FTextFieldControl.managed(controller: _address),
              enabled: widget.enabled,
              label: Text(translations.signIn.serverAddress),
              description: value.text.trimLeft().toLowerCase().startsWith('http://') ? Text(translations.signIn.httpWarning) : null,
              error: error == null ? null : Text(error),
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              onSubmit: (_) => save(),
            ),
            if (edited)
              FButton(
                onPress: widget.enabled ? save : null,
                prefix: const Icon(FLucideIcons.check),
                child: Text(translations.common.save),
              )
            else
              ...widget.children,
            if (value.text.trim() != defaultInstance)
              FButton(
                variant: FButtonVariant.ghost,
                onPress: widget.enabled
                    ? () {
                        _address.text = defaultInstance;
                        save();
                      }
                    : null,
                child: Flexible(child: Text(translations.signIn.resetServer)),
              ),
          ],
        );
      },
    );
  }
}
