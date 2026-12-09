import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/sign_in/presentation/instance_settings.dart';
import 'package:cafe_latte/features/sign_in/presentation/login_page.dart';
import 'package:cafe_latte/features/subscription/presentation/subscription_panel.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Identity, subscription and server connection of the open notebook.
class AccountPage extends ConsumerWidget {
  /// Creates the account page.
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Workspace w = ref.watch(workspaceProvider);
    final Session? s = w.session;
    if (s == null) {
      return const SizedBox.shrink();
    }

    /// Close the notebook, then go back to the welcome screen or straight to the sign-in form when [signIn].
    Future<void> leave({bool signIn = false}) async {
      try {
        await w.close();
        if (context.mounted && signIn) {
          await Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute<void>(builder: (_) => const LoginPage()),
            (route) => route.isFirst,
          );
        } else if (context.mounted) {
          Navigator.popUntil(context, (route) => route.isFirst);
        }
      } catch (e) {
        if (context.mounted) {
          feedback(context, message(e));
        }
      }
    }

    /// Confirm the notebook at the time the dialog opened, even if the session changes.
    Future<void> erase() async {
      final bool confirmed = await confirmAction(
        context,
        title: s.local ? translations.account.eraseLocalAction : translations.account.eraseAction,
        text: s.local ? translations.account.eraseLocalPrompt : translations.account.erasePrompt(email: s.email, origin: s.origin),
        confirm: translations.account.eraseConfirm,
      );
      if (!confirmed || !context.mounted) {
        return;
      }
      try {
        await w.eraseNotebook(s);
        if (context.mounted) {
          Navigator.popUntil(context, (route) => route.isFirst);
        }
      } catch (e) {
        if (context.mounted) {
          feedback(context, message(e));
        }
      }
    }

    return SubPage(
      title: translations.common.myAccount,
      children: [
        // The same green identity card as the web account page.
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.palette.chrome,
            borderRadius: BorderRadius.circular(LatteRadius.lg),
          ),
          child: Padding(
            padding: const EdgeInsets.all(LatteSpace.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: context.palette.chromeRaised,
                    borderRadius: BorderRadius.circular(LatteRadius.md),
                  ),
                  child: Icon(FLucideIcons.bookOpen, color: context.palette.onChromeAccent),
                ),
                const SizedBox(height: LatteSpace.lg),
                Text(
                  s.local ? translations.account.localNotebook : translations.account.syncedNotebook,
                  style: display.copyWith(fontSize: LatteTextSize.headline, color: context.palette.onChromeStrong),
                ),
                const SizedBox(height: LatteSpace.xs),
                Text(
                  s.local ? translations.account.savedOnDevice : s.email,
                  style: TextStyle(color: context.palette.onChromeMuted),
                ),
                if (!s.local)
                  Text(
                    s.origin,
                    style: TextStyle(color: context.palette.onChromeMuted),
                  ),
                const SizedBox(height: LatteSpace.lg),
                FButton(
                  variant: FButtonVariant.secondary,
                  mainAxisSize: MainAxisSize.min,
                  onPress: w.syncing ? null : leave,
                  prefix: const Icon(FLucideIcons.logOut),
                  child: Text(
                    s.local ? translations.account.closeLocalNotebook : translations.account.signOut,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: LatteSpace.lg),
        if (!s.local)
          SubscriptionPanel(
            key: ObjectKey(s),
            session: s,
            apiKey: SubscriptionPanel.keyFor(s),
          ),
        PaperPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const InstanceSetting(),
              if (s.local || w.preferredInstance != s.origin) ...[
                const SizedBox(height: LatteSpace.sm),
                FButton(
                  variant: FButtonVariant.outline,
                  onPress: w.syncing ? null : () => leave(signIn: true),
                  child: Text(translations.account.signInToServer),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: LatteSpace.lg),
        PaperPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              CardTitle(icon: FLucideIcons.trash2, text: s.local ? translations.account.eraseLocalTitle : translations.account.eraseTitle),
              Text(s.local ? translations.account.eraseLocalHint : translations.account.eraseHint),
              FButton(
                variant: FButtonVariant.outline,
                mainAxisSize: MainAxisSize.min,
                onPress: w.syncing ? null : erase,
                child: Text(s.local ? translations.account.eraseLocalAction : translations.account.eraseAction, style: TextStyle(color: context.theme.colors.destructive)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
