import 'package:cafe_latte/core/diagnostics/diagnostics.dart';
import 'package:cafe_latte/core/utils/text.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/latte_brand.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/sign_in/presentation/instance_settings.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

/// Sign in by email to a selected instance or open the device-only notebook.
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
  bool waiting = false;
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
        if (widget.reconnect && mounted) {
          Navigator.pop(context);
        }
      } else {
        await w.api.requestCode(url, address);
        if (mounted) {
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

  Future<void> openLocal() async {
    try {
      await ref.read(workspaceProvider).open(const Session.local());
    } catch (e) {
      if (mounted) {
        setState(() => error = translations.signIn.localFailed);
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
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The notebook cover of the web sign-in page: today's date on the green board.
        DecoratedBox(
          decoration: BoxDecoration(
            color: espresso,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LatteBrand(width: 190, inverse: true),
                const SizedBox(height: 26),
                Text(
                  capitalized(DateFormat('EEEE', 'fr_FR').format(today)),
                  style: const TextStyle(color: Color(0xffecdfd2)),
                ),
                Text(
                  DateFormat('d MMMM', 'fr_FR').format(today),
                  style: display.copyWith(
                    fontSize: 40,
                    color: cream,
                    letterSpacing: -1,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          sent ? translations.signIn.checkEmails : translations.signIn.openMyNotebook,
          style: display.copyWith(fontSize: 30),
        ),
        const SizedBox(height: 6),
        Text(
          sent ? translations.signIn.codeSent(text: email.text.trim()) : translations.signIn.codeHint,
          style: const TextStyle(color: muted),
        ),
        const SizedBox(height: 18),
        if (!sent) ...[
          if (widget.reconnect) Text(widget.initialInstance, style: const TextStyle(color: muted)) else InstanceSetting(enabled: !waiting),
          const SizedBox(height: 14),
          FTextField.email(
            control: FTextFieldControl.managed(controller: email),
            enabled: !waiting && !widget.reconnect,
            label: Text(translations.signIn.email),
            textInputAction: TextInputAction.go,
            onSubmit: (_) => submit(),
          ),
        ] else
          FTextField(
            control: FTextFieldControl.managed(controller: code),
            label: Text(translations.signIn.code),
            keyboardType: TextInputType.number,
            maxLength: 6,
            autofillHints: const [AutofillHints.oneTimeCode],
            onSubmit: (_) => submit(),
          ),
        if (error != null) ...[
          const SizedBox(height: 14),
          FAlert(
            variant: FAlertVariant.destructive,
            icon: const Icon(FLucideIcons.triangleAlert),
            title: Text(error!),
          ),
        ],
        const SizedBox(height: 18),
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
        const SizedBox(height: 6),
        if (sent)
          FButton(
            variant: FButtonVariant.ghost,
            onPress: waiting
                ? null
                : () => setState(() {
                    codeOrigin = null;
                    error = null;
                    code.clear();
                  }),
            child: Text(translations.signIn.requestAnotherCode),
          ),
        if (!sent)
          FButton(
            variant: FButtonVariant.ghost,
            onPress: waiting ? null : openPrivacy,
            child: Text(translations.signIn.privacy),
          ),
        if (!sent && diagnosticsEndpoint != null)
          Text(
            diagnosticsNotice,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted),
          ),
        if (!widget.reconnect && !sent) ...[
          FButton(
            variant: FButtonVariant.ghost,
            onPress: waiting ? null : openLocal,
            child: Text(translations.signIn.useOffline),
          ),
          Text(
            translations.signIn.offlineHint,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted),
          ),
        ],
      ],
    );
    return FScaffold(
      header: widget.reconnect
          ? FHeader.nested(
              title: Text(translations.signIn.title),
              prefixes: [
                FHeaderAction.back(
                  semanticsLabel: translations.common.back,
                  onPress: () => Navigator.maybePop(context),
                ),
              ],
            )
          : null,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: form,
            ),
          ),
        ),
      ),
    );
  }
}
