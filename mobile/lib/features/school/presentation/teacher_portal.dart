import 'package:cafe_latte/core/network/api_exception.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/progress_dialog.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/design/widgets/service_panel.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/journal/domain/journal_status.dart';
import 'package:cafe_latte/features/journal/presentation/journal_conflicts.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/school/data/teacher_qr.dart';
import 'package:cafe_latte/features/school/presentation/teacher_qr_scanner.dart';
import 'package:cafe_latte/features/school/presentation/teacher_reconnect.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:url_launcher/url_launcher.dart';

/// Link to the teacher's PRONOTE account.
class TeacherPortal extends ConsumerStatefulWidget {
  /// Creates the teacher portal page.
  const TeacherPortal({super.key, this.school});

  /// School portal to connect, when the connection must be renewed.
  final String? school;
  @override
  ConsumerState<TeacherPortal> createState() => _TeacherPortalState();
}

class _TeacherPortalState extends ConsumerState<TeacherPortal> {
  final portal = TextEditingController();
  final username = TextEditingController();
  final password = TextEditingController();
  final temporary = TextEditingController();
  final pin = TextEditingController();
  String method = 'qr';
  String challenge = '';
  String challengePortal = '';
  Json? qr;
  void resetPair() {
    qr = null;
    challenge = '';
    challengePortal = '';
    temporary.clear();
    pin.clear();
    password.clear();
  }

  late final Session session;
  Json? state;
  String notice = '';
  String? error;
  String selected = '';
  String? reconnectPortal;
  bool working = false;
  // A linked school only shows the login methods when the user renews its connection.
  late bool renewing = widget.school != null;
  @override
  void initState() {
    super.initState();
    session = ref.read(workspaceProvider).session!;
    selected = widget.school ?? '';
    run(loadStatus);
  }

  @override
  void dispose() {
    portal.dispose();
    username.dispose();
    password.dispose();
    temporary.dispose();
    pin.dispose();
    super.dispose();
  }

  /// Calls the server behind the waiting dialog, as PRONOTE may take several seconds to answer.
  Future<Json> request(String path, [Json? body]) {
    final Workspace w = ref.read(workspaceProvider);
    if (w.session != session) {
      throw FormatException(translations.school.accountChanged);
    }
    return runWithProgress(
      context,
      label: translations.school.waitingForPronote,
      task: () => w.api.call(
        session.origin,
        path,
        token: session.token,
        method: body == null ? 'GET' : 'POST',
        body: body,
      ),
    );
  }

  Future<void> loadStatus() async {
    final Json value = await request('integrations/teacher');
    if (!mounted) {
      return;
    }
    state = value;
    final List<dynamic> options = [...?value['schools'] as List<dynamic>?];
    selected = options.any((s) => s['portal'] == selected) ? selected : value['portal'] as String? ?? '';
    portal.text = selected;
    resumePin();
  }

  /// The server only discloses PIN prompts started by this notebook session.
  Json? get selectedSchool {
    final List<dynamic> schools = state?['schools'] as List<dynamic>? ?? [];
    return schools.whereType<Json>().where((entry) => entry['portal'] == selected).firstOrNull;
  }

  /// Switching schools preserves the prompt until the PIN is submitted.
  void resumePin() {
    if (selectedSchool?['challenge'] case final String id) {
      challenge = id;
      challengePortal = selected;
      renewing = true;
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (working) {
      return;
    }
    setState(() {
      working = true;
      notice = '';
      error = null;
      reconnectPortal = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        reconnectPortal = e is ApiException ? e.reconnectPortal : null;
        error = message(e);
      }
    } finally {
      if (mounted) {
        setState(() => working = false);
      }
    }
  }

  Future<void> chooseQr(bool camera) async {
    final Json? data = camera
        ? await Navigator.push<Json>(
            context,
            MaterialPageRoute(builder: (_) => const TeacherQrScanner()),
          )
        : await readQrFile();
    if (mounted && data != null) {
      setState(() => qr = data);
    }
  }

  /// Opens the selected ENT, or resolves the school's PRONOTE address through the instance.
  Future<void> openSchoolPortal(String entUrl) async {
    String address = entUrl;
    if (address.isEmpty) {
      final Json result = await request('integrations/teacher', {
        'action': 'entStart',
        'portal': portal.text.trim(),
      });
      if (!mounted) {
        return;
      }
      address = result['entUrl'] as String? ?? '';
    }
    final Uri? url = Uri.tryParse(address);
    if (url == null || url.scheme != 'https' || url.host.isEmpty || url.userInfo.isNotEmpty || !await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw FormatException(translations.school.portalFailed);
    }
  }

  Future<void> pair() async {
    Json input;
    if (challenge.isNotEmpty) {
      if (!RegExp(r'^\d{4,6}$').hasMatch(pin.text)) {
        throw FormatException(translations.school.pinRequired);
      }
      input = {
        'action': 'devicePin',
        'portal': challengePortal,
        'challenge': challenge,
        'pin': pin.text,
      };
      if (selectedSchool?['challenge'] == challenge) {
        selectedSchool?.remove('challenge');
      }
      challenge = '';
      pin.clear();
    } else if (method == 'qr') {
      if (qr == null || !RegExp(r'^\d{4}$').hasMatch(temporary.text)) {
        throw FormatException(
          translations.school.qrCodeRequired,
        );
      }
      input = {'action': 'deviceQr', 'qr': qr, 'code': temporary.text};
    } else {
      if (username.text.trim().isEmpty || password.text.isEmpty) {
        throw FormatException(translations.school.credentialsRequired);
      }
      input = {
        'action': 'devicePassword',
        'portal': portal.text.trim(),
        'username': username.text.trim(),
        'password': password.text,
      };
      password.clear();
    }
    final Json result = await request('integrations/teacher', input);
    if (!mounted) {
      return;
    }
    resetPair();
    if (result['challenge'] is String) {
      challenge = result['challenge'] as String;
      challengePortal = result['portal'] as String;
      return;
    }
    selected = result['portal'] as String;
    renewing = false;
    await loadStatus();
    if (!mounted) {
      return;
    }
    await ref.read(workspaceProvider).sync();
    if (mounted && widget.school == selected) {
      Navigator.pop(context, true);
      return;
    }
    notice = (result['notice'] ?? translations.school.linked(changed: (result['changed'] ?? 0) as Object)) as String;
  }

  Future<void> unlink() async {
    final bool ok = await confirmAction(
      context,
      title: translations.school.unlinkTitle,
      text: translations.school.unlinkDescription,
      confirm: translations.school.unlink,
    );
    if (!ok || !mounted) {
      return;
    }
    await request('integrations/teacher', {
      'action': 'unlink',
      'portal': selected,
    });
    selected = '';
    resetPair();
    await loadStatus();
    notice = translations.school.unlinked;
  }

  /// Renews the connection to [school], then reloads the linked schools.
  Future<void> renew(String school) async {
    if (await reconnectTeacher(context, ref.read(workspaceProvider), school) && mounted) {
      await run(loadStatus);
    }
  }

  Future<void> calendar() async {
    final Json changed = await request('integrations/pronote/refresh', {
      'force': true,
      'portal': selected,
    });
    if (!mounted) {
      return;
    }
    await ref.read(workspaceProvider).sync();
    notice = translations.school.coursesChanged(changed: changed['changed'] as Object);
  }

  /// Changes the way the teacher links their account, unless a request is running.
  void chooseMethod(String choice) {
    if (working) {
      return;
    }
    setState(() {
      resetPair();
      notice = '';
      error = null;
      method = choice;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<dynamic, dynamic>> schools = (state?['schools'] as List<dynamic>? ?? []).whereType<Map<dynamic, dynamic>>().toList();
    final bool linked = schools.any((s) => s['portal'] == selected);
    final List<Map<dynamic, dynamic>> options = schools;
    final String label = schools.where((s) => s['portal'] == selected).firstOrNull?['label'] as String? ?? '';
    final bool native = state?['native'] == true;
    final bool enabled = !working && native;
    final bool showModes = !linked || renewing || reconnectPortal != null;
    return SubPage(
      title: 'PRONOTE',
      children: [
        if (ref.watch(journalStatusProvider.select((j) => j.conflicts.isNotEmpty))) ...[
          const JournalConflictLink(),
          const SizedBox(height: LatteSpace.lg),
        ],
        if (native) ...[
          if (options.isNotEmpty) ...[
            FSelect<String>(
              key: ValueKey(('school', selected)),
              label: Text(translations.common.school),
              enabled: !working,
              items: {
                for (final school in options) Uri.parse(school['portal'] as String).host: school['portal'] as String,
                translations.school.addSchool: '',
              },
              control: FSelectControl.managed(
                initial: options.any((s) => s['portal'] == selected) ? selected : '',
                onChange: (value) => setState(() {
                  resetPair();
                  renewing = false;
                  selected = value ?? '';
                  portal.text = selected;
                  resumePin();
                }),
              ),
            ),
            const SizedBox(height: LatteSpace.lg),
          ],
          if (linked)
            _LinkedAccount(
              label: label,
              showModes: showModes,
              needsPin: challenge.isNotEmpty,
              renewing: renewing,
              onRefresh: enabled ? () => run(calendar) : null,
              onToggleModes: working
                  ? null
                  : () => setState(() {
                      resetPair();
                      renewing = !renewing;
                    }),
              onUnlink: working ? null : () => run(unlink),
            ),
          if (showModes)
            _ConnectionModes(
              key: ValueKey(selected),
              linked: linked,
              method: method,
              working: working,
              needsPin: challenge.isNotEmpty,
              pin: pin,
              portal: portal,
              qr: qr,
              temporary: temporary,
              username: username,
              password: password,
              entPortals: (state?['entPortals'] as List?)?.whereType<Json>().toList() ?? const [],
              onMethod: chooseMethod,
              onPair: () => run(pair),
              onChooseQr: (camera) => run(() => chooseQr(camera)),
              onOpenPortal: (url) => run(() => openSchoolPortal(url)),
            ),
        ],
        if (!working && state != null && !native) NotebookAlert(translations.school.teacherUnavailable, icon: FLucideIcons.info),
        if (working) ...[const SizedBox(height: LatteSpace.lg), const FProgress()],
        if (error != null || reconnectPortal != null) ...[
          if (state != null) const SizedBox(height: LatteSpace.lg),
          if (state == null || reconnectPortal != null)
            ServicePanel(
              title: translations.school.teacherConnection,
              icon: FLucideIcons.link2,
              message: error,
              actions: [
                if (reconnectPortal case final String school) (label: translations.common.renewConnection, onPress: working ? null : () => renew(school)),
                if (state == null) (label: translations.common.retry, onPress: working ? null : () => run(loadStatus)),
              ],
            )
          else
            ErrorNotice(error!),
        ],
        if (notice.isNotEmpty) ...[
          const SizedBox(height: LatteSpace.lg),
          NotebookAlert(notice, icon: FLucideIcons.info),
        ],
      ],
    );
  }
}

/// A text field of the linking form.
class _PortalField extends StatelessWidget {
  /// Creates a field editing [controller].
  const _PortalField({
    required this.controller,
    required this.label,
    this.hint,
    this.obscure = false,
    this.maxLength,
    this.keyboard,
    this.autofill,
  });

  /// Text being edited.
  final TextEditingController controller;

  /// Field label.
  final String label;

  /// Example shown while the field is empty.
  final String? hint;

  /// Whether the text is a secret to hide.
  final bool obscure;

  /// Longest text accepted.
  final int? maxLength;

  /// Keyboard suited to the text.
  final TextInputType? keyboard;

  /// Hints for the password manager.
  final Iterable<String>? autofill;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: LatteSpace.md),
    child: FTextField(
      control: FTextFieldControl.managed(controller: controller),
      label: Text(label),
      hint: hint,
      obscureText: obscure,
      maxLength: maxLength,
      keyboardType: keyboard,
      autocorrect: false,
      enableSuggestions: !obscure,
      autofillHints: autofill,
    ),
  );
}

/// The linked account, as the identity card of the web PRONOTE page.
class _LinkedAccount extends StatelessWidget {
  /// Creates the card of the account named [label].
  const _LinkedAccount({
    required this.label,
    required this.showModes,
    required this.needsPin,
    required this.renewing,
    required this.onRefresh,
    required this.onToggleModes,
    required this.onUnlink,
  });

  /// Name of the linked account.
  final String label;

  /// Whether the ways to link the account are shown below.
  final bool showModes;

  /// A pending PIN takes the place of the QR and password choices.
  final bool needsPin;

  /// Whether the user is renewing the connection.
  final bool renewing;

  /// Refreshes the list of lessons, or null while it cannot be refreshed.
  final VoidCallback? onRefresh;

  /// Shows or hides the ways to renew the connection.
  final VoidCallback? onToggleModes;

  /// Unlinks the school.
  final VoidCallback? onUnlink;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PaperPanel(
        color: context.palette.foam,
        border: context.palette.foam,
        padding: const EdgeInsets.all(LatteSpace.lg),
        child: Row(
          children: [
            Icon(FLucideIcons.circleUser, color: context.palette.espresso, size: 26),
            const SizedBox(width: LatteSpace.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: context.palette.espresso,
                      fontWeight: LatteWeight.bold,
                    ),
                  ),
                  if (!needsPin)
                    Text(
                      showModes ? translations.school.chooseRenewMode : translations.school.accountLinked,
                      style: TextStyle(color: context.palette.muted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: LatteSpace.md),
      if (!showModes) ...[
        FButton(
          onPress: onRefresh,
          prefix: const Icon(FLucideIcons.refreshCw),
          child: Text(translations.school.refreshCourses),
        ),
        const SizedBox(height: LatteSpace.sm),
      ],
      Row(
        children: [
          Expanded(
            child: FButton(
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.sm,
              mainAxisAlignment: MainAxisAlignment.start,
              onPress: onToggleModes,
              prefix: Icon(
                renewing ? FLucideIcons.chevronUp : FLucideIcons.rotateCw,
              ),
              child: Flexible(
                child: Text(renewing ? translations.school.hideModes : translations.common.renewConnection),
              ),
            ),
          ),
          FButton(
            variant: FButtonVariant.ghost,
            size: FButtonSizeVariant.sm,
            mainAxisSize: MainAxisSize.min,
            style: FButtonStyleDelta.delta(
              contentStyle: FButtonContentStyleDelta.delta(
                textStyle: FVariantsDelta.delta([
                  .all(TextStyleDelta.delta(color: context.palette.danger)),
                ]),
                iconStyle: FVariantsDelta.delta([
                  .all(IconThemeDataDelta.delta(color: context.palette.danger)),
                ]),
              ),
            ),
            onPress: onUnlink,
            prefix: const Icon(FLucideIcons.unlink),
            child: Text(translations.school.unlink),
          ),
        ],
      ),
    ],
  );
}

/// Links a teacher account by QR code or PRONOTE credentials.
class _ConnectionModes extends StatelessWidget {
  /// Creates the linking form.
  const _ConnectionModes({
    super.key,
    required this.linked,
    required this.method,
    required this.working,
    required this.needsPin,
    required this.pin,
    required this.portal,
    required this.qr,
    required this.temporary,
    required this.username,
    required this.password,
    required this.entPortals,
    required this.onMethod,
    required this.onPair,
    required this.onChooseQr,
    required this.onOpenPortal,
  });

  /// Whether the school is already linked, which hides its address.
  final bool linked;

  /// Selected pairing method (QR code or PRONOTE credentials).
  final String method;

  /// Whether a request is running.
  final bool working;

  /// Whether PRONOTE asks for the security PIN.
  final bool needsPin;

  /// Security PIN of the PRONOTE account.
  final TextEditingController pin;

  /// Address or UAI code of the school portal.
  final TextEditingController portal;

  /// Data read from the account QR code.
  final Json? qr;

  /// Four-digit code chosen for the QR code.
  final TextEditingController temporary;

  /// PRONOTE username.
  final TextEditingController username;

  /// PRONOTE password.
  final TextEditingController password;

  /// ENT portals offered by the server.
  final List<Json> entPortals;

  /// Called with the chosen way to link.
  final ValueChanged<String> onMethod;

  /// Sends the linking request.
  final VoidCallback onPair;

  /// Reads the QR code with the camera, or from an image when false.
  final ValueChanged<bool> onChooseQr;

  /// Opens an ENT URL, or the school's PRONOTE portal for an empty value.
  final ValueChanged<String> onOpenPortal;

  /// Keeps both QR actions readable in equal-width buttons on a narrow phone.
  static const FButtonStyleDelta _qrButtonStyle = FButtonStyleDelta.delta(
    contentStyle: FButtonContentStyleDelta.delta(
      padding: EdgeInsetsGeometryDelta.value(EdgeInsets.symmetric(horizontal: LatteSpace.sm, vertical: LatteSpace.lg)),
      spacing: LatteSpace.xs,
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(height: linked ? 18 : 0),
      if (needsPin) ...[
        _PortalField(
          controller: pin,
          label: translations.school.pin,
          obscure: true,
          maxLength: 6,
          keyboard: TextInputType.number,
        ),
        FButton(
          onPress: working ? null : onPair,
          child: Text(translations.school.checkPin),
        ),
        const SizedBox(height: LatteSpace.sm),
        FButton(
          variant: .outline,
          onPress: working ? null : () => onMethod(method),
          child: Text(translations.common.cancel),
        ),
      ] else ...[
        Text(
          translations.school.linkHint,
          style: TextStyle(color: context.palette.muted),
        ),
        const SizedBox(height: LatteSpace.md),
        Text(
          translations.school.mode,
          style: const TextStyle(fontWeight: LatteWeight.semibold),
        ),
        const SizedBox(height: LatteSpace.sm),
        Segmented<String>(
          label: translations.school.mode,
          icons: const {'qr': FLucideIcons.qrCode, 'password': FLucideIcons.keyRound},
          wrapLabels: true,
          values: {
            'qr': translations.school.qrCode,
            'password': translations.school.username,
          },
          value: method,
          onChanged: onMethod,
        ),
        const SizedBox(height: LatteSpace.lg),
        if (method != 'qr' && !linked)
          _PortalField(
            controller: portal,
            label: translations.school.portal,
            hint: '0000001A',
          ),
        if (method == 'qr') ...[
          if (qr case final Json qr) ...[
            NotebookAlert(translations.school.qrRead(host: Uri.parse(qr['url'] as String).host), icon: FLucideIcons.qrCode),
            const SizedBox(height: LatteSpace.md),
            _PortalField(
              controller: temporary,
              label: translations.school.qrCodeLabel,
              obscure: true,
              maxLength: 4,
              keyboard: TextInputType.number,
            ),
          ],
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: LatteSpace.sm,
              children: [
                Expanded(
                  child: FButton(
                    variant: qr == null ? FButtonVariant.primary : FButtonVariant.outline,
                    style: _qrButtonStyle,
                    onPress: working ? null : () => onChooseQr(true),
                    prefix: const Icon(FLucideIcons.scanQrCode),
                    child: Flexible(child: Text(translations.common.scanQr, textAlign: .center)),
                  ),
                ),
                Expanded(
                  child: FButton(
                    variant: FButtonVariant.outline,
                    style: _qrButtonStyle,
                    onPress: working ? null : () => onChooseQr(false),
                    prefix: const Icon(FLucideIcons.image),
                    child: Flexible(child: Text(translations.school.import, textAlign: .center)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: LatteSpace.md),
        ],
        if (method == 'password') ...[
          _PortalField(
            controller: username,
            label: translations.school.username,
            autofill: const [AutofillHints.username],
          ),
          _PortalField(
            controller: password,
            label: translations.school.password,
            obscure: true,
            autofill: const [AutofillHints.password],
          ),
          Text(
            translations.school.credentialsWarning,
            style: TextStyle(color: context.palette.muted),
          ),
          const SizedBox(height: LatteSpace.md),
        ],
        if (method == 'qr' && qr == null)
          _QrHelp(
            portal: portal,
            linked: linked,
            portals: entPortals,
            working: working,
            onOpen: onOpenPortal,
          ),
        if (method != 'qr' || qr != null)
          FButton(
            onPress: working ? null : onPair,
            child: Flexible(child: Text(translations.school.linkTeacherAccount, textAlign: .center)),
          ),
      ],
    ],
  );
}

/// Explains how to get the pairing QR and provides shortcuts to the school's portals.
class _QrHelp extends StatefulWidget {
  /// Creates the optional help shown alongside the scanner and image picker.
  const _QrHelp({required this.portal, required this.linked, required this.portals, required this.working, required this.onOpen});

  /// UAI code or address used to open PRONOTE directly.
  final TextEditingController portal;

  /// Whether the current school already supplies its portal address.
  final bool linked;

  /// ENT names and HTTPS addresses supplied by the instance.
  final List<Json> portals;

  /// Whether another action is in progress.
  final bool working;

  /// Opens the selected ENT URL or resolves the current school for an empty value.
  final ValueChanged<String> onOpen;

  @override
  State<_QrHelp> createState() => _QrHelpState();
}

/// Keeps the portal selection local to the QR instructions.
class _QrHelpState extends State<_QrHelp> {
  /// Empty when the teacher uses the school's PRONOTE address.
  String entUrl = '';

  /// Keeps the instructions open while the teacher chooses a portal.
  bool expanded = false;

  @override
  Widget build(BuildContext context) => FAccordion(
    control: FAccordionControl.lifted(
      expanded: (_) => expanded,
      onChange: (_, value) => setState(() => expanded = value),
    ),
    children: [
      FAccordionItem(
        title: Text(translations.school.qrHelp),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: LatteSpace.md,
          children: [
            Text(translations.school.qrHint),
            if (widget.portals.isNotEmpty)
              FSelect<String>(
                label: Text(translations.school.entPortal),
                enabled: !widget.working,
                items: {
                  translations.school.teacherSpace: '',
                  for (final Json provider in widget.portals) provider['name'] as String: provider['url'] as String,
                },
                control: FSelectControl.managed(
                  onChange: (value) => setState(() => entUrl = value ?? ''),
                  initial: entUrl,
                ),
              ),
            if (entUrl.isEmpty && !widget.linked)
              _PortalField(
                controller: widget.portal,
                label: translations.school.portal,
                hint: '0000001A',
              ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: widget.portal,
              builder: (context, address, _) => FButton(
                variant: FButtonVariant.outline,
                prefix: const Icon(FLucideIcons.externalLink),
                onPress: widget.working || (entUrl.isEmpty && address.text.trim().isEmpty) ? null : () => widget.onOpen(entUrl),
                child: Flexible(child: Text(entUrl.isEmpty ? translations.school.openTeacherPortal : translations.school.openEnt, textAlign: .center)),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
