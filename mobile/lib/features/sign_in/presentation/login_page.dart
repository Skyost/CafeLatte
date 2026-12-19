import 'package:cafe_latte/core/diagnostics/diagnostics.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/sign_in/presentation/instance_settings.dart';
import 'package:cafe_latte/features/sign_in/presentation/login_challenge.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Sign in by email with a one-time code, the server being set in the advanced settings.
class LoginPage extends ConsumerStatefulWidget {
  /// Creates the sign-in page.
  const LoginPage({
    super.key,
    this.initialInstance = '',
    this.initialEmail = '',
    this.reconnect = false,
  });

  /// Server address to prefill when reopening the sign-in screen.
  final String initialInstance;

  /// Email address to prefill when reopening the sign-in screen.
  final String initialEmail;

  /// Whether the screen is renewing a previously opened session.
  final bool reconnect;
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  String get origin => widget.reconnect ? widget.initialInstance : ref.read(workspaceProvider).preferredInstance;
  late final email = TextEditingController(text: widget.initialEmail);
  final code = TextEditingController();
  final server = GlobalKey<InstanceSettingState>();
  bool waiting = false;

  /// Keeps the server field in sight while its error is displayed.
  bool advanced = false;
  String? codeOrigin;
  String? error;
  bool get sent => codeOrigin != null;
  @override
  void dispose() {
    email.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (waiting) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    // An address typed in the advanced settings applies even without saving it first.
    if (server.currentState?.save() != null) {
      // The field shows its own error, so it only has to be in view.
      setState(() {
        error = null;
        advanced = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (server.currentContext case final BuildContext field) {
          Scrollable.ensureVisible(field, alignment: .5, duration: const Duration(milliseconds: 200));
        }
      });
      return;
    }
    setState(() {
      waiting = true;
      error = null;
    });
    try {
      final String url = codeOrigin ?? normalizeOrigin(origin);
      final String address = email.text.trim().toLowerCase();
      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
        throw FormatException(translations.signIn.invalidEmail);
      }
      final Workspace w = ref.read(workspaceProvider);
      if (sent) {
        if (!RegExp(r'^\d{6}$').hasMatch(code.text.trim())) {
          throw FormatException(translations.signIn.codeRequired);
        }
        await w.open(await w.api.verify(url, address, code.text.trim()));
        // The agenda replaces the welcome screen underneath this pushed form.
        if (mounted) {
          await Navigator.maybePop(context);
        }
      } else {
        final bool requested = await w.api.requestCode(
          url,
          address,
          challenge: () async {
            if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
              return null;
            }
            return showLoginChallenge(context, url);
          },
        );
        if (mounted && requested) {
          setState(() => codeOrigin = url);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = message(e));
      }
    } finally {
      if (mounted) {
        setState(() => waiting = false);
      }
    }
  }

  Future<void> openPrivacy() async {
    try {
      final String instance = normalizeOrigin(origin);
      if (!await launchUrl(
        Uri.parse('$instance/confidentialite'),
        mode: LaunchMode.externalApplication,
      )) {
        throw FormatException(
          translations.signIn.privacyFailed,
        );
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() => error = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = translations.signIn.privacyFailed,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => FScaffold(
    header: FHeader.nested(
      style: headerStyle,
      title: Text(translations.signIn.title),
      prefixes: [
        FHeaderAction.back(
          semanticsLabel: translations.common.back,
          onPress: () => Navigator.maybePop(context),
        ),
      ],
    ),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(LatteSpace.sm, LatteSpace.md, LatteSpace.sm, LatteSpace.xxl),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _LoginHeading(
                  text: sent ? translations.signIn.checkEmails : translations.signIn.openMyNotebook,
                  subtitle: sent ? translations.signIn.codeSent(text: email.text.trim()) : translations.signIn.codeHint,
                ),
                const SizedBox(height: LatteSpace.sm),
                if (sent)
                  FTextField(
                    control: FTextFieldControl.managed(controller: code),
                    label: Text(translations.signIn.code),
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    onSubmit: (_) => submit(),
                  )
                else
                  FTextField.email(
                    control: FTextFieldControl.managed(controller: email),
                    enabled: !waiting && !widget.reconnect,
                    label: Text(translations.signIn.email),
                    description: widget.reconnect ? Text(widget.initialInstance) : null,
                    textInputAction: TextInputAction.go,
                    onSubmit: (_) => submit(),
                  ),
                if (error != null) ...[
                  const SizedBox(height: LatteSpace.lg),
                  ErrorNotice(error!),
                ],
                const SizedBox(height: LatteSpace.xl),
                FButton(
                  onPress: waiting ? null : submit,
                  prefix: waiting ? const FCircularProgress(size: FCircularProgressSizeVariant.sm) : null,
                  suffix: waiting ? null : const Icon(FLucideIcons.arrowRight),
                  child: Text(
                    waiting
                        ? translations.signIn.waiting
                        : sent
                        ? translations.signIn.signIn
                        : translations.signIn.requestCode,
                  ),
                ),
                if (sent) ...[
                  const SizedBox(height: LatteSpace.sm),
                  FButton(
                    variant: FButtonVariant.outline,
                    onPress: waiting
                        ? null
                        : () => setState(() {
                            codeOrigin = null;
                            error = null;
                            code.clear();
                          }),
                    child: Text(translations.signIn.requestAnotherCode),
                  ),
                ] else ...[
                  const SizedBox(height: LatteSpace.xxxl),
                  if (!widget.reconnect) _AdvancedSettings(server: server, enabled: !waiting, expanded: advanced, onExpanded: (value) => setState(() => advanced = value)),
                  const SizedBox(height: LatteSpace.xl),
                  _PrivacyFooter(onOpen: waiting ? null : openPrivacy),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The server choice, folded away since most teachers keep the default one.
class _AdvancedSettings extends StatelessWidget {
  const _AdvancedSettings({required this.server, required this.enabled, required this.expanded, required this.onExpanded});

  /// Whether the server field is shown.
  final bool expanded;

  /// Called when the teacher folds or unfolds the settings.
  final ValueChanged<bool> onExpanded;

  /// Gives the form access to an address typed without being saved.
  final GlobalKey<InstanceSettingState> server;

  /// Whether the server can be changed, which it cannot while a code is requested.
  final bool enabled;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.palette.line)),
    ),
    child: FAccordion(
      control: FAccordionControl.lifted(expanded: (_) => expanded, onChange: (_, value) => onExpanded(value)),
      children: [
        FAccordionItem(
          icon: const Icon(FLucideIcons.chevronDown),
          title: Row(
            spacing: LatteSpace.sm,
            children: [
              Icon(FLucideIcons.slidersHorizontal, size: 18, color: context.palette.muted),
              Flexible(child: Text(translations.signIn.advanced)),
            ],
          ),
          child: InstanceSetting(key: server, enabled: enabled),
        ),
      ],
    ),
  );
}

/// The privacy policy of the chosen server and what this build reports on errors.
class _PrivacyFooter extends StatelessWidget {
  const _PrivacyFooter({required this.onOpen});

  /// Opens the policy, or null while the form is busy.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Column(
    spacing: LatteSpace.xs,
    children: [
      FButton(
        variant: FButtonVariant.ghost,
        mainAxisSize: MainAxisSize.min,
        onPress: onOpen,
        prefix: const Icon(FLucideIcons.shieldCheck),
        child: Text(translations.signIn.privacy),
      ),
      if (diagnosticsEndpoint != null)
        Text(
          diagnosticsNotice,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.palette.muted, fontSize: LatteTextSize.sm),
        ),
    ],
  );
}

/// What the current step of the sign-in asks for.
class _LoginHeading extends StatelessWidget {
  /// Creates the heading with its explanation.
  const _LoginHeading({required this.text, required this.subtitle});

  /// Name of the step.
  final String text;

  /// Explanation shown under the name.
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: LatteSpace.lg),
    child: Column(
      crossAxisAlignment: .start,
      spacing: LatteSpace.xs,
      children: [
        Text(text, style: display.copyWith(fontSize: LatteTextSize.page, letterSpacing: -1)),
        Text(subtitle, style: TextStyle(color: context.palette.muted)),
      ],
    ),
  );
}
