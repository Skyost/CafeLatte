import 'package:cafe_latte/core/network/api_exception.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/progress_dialog.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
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

/// Link to the teacher's PRONOTE account, and the journal of one lesson when [itemId] is given.
class TeacherPortal extends ConsumerStatefulWidget {
  /// Creates the teacher portal page.
  const TeacherPortal({super.key, this.itemId, this.school});

  /// Lesson whose journal is shown.
  final String? itemId;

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
  Json state = {};
  Json comparison = {};
  int selectedBlock = -1;
  List<String> typeOptions = [];
  String? selectedType;
  String notice = '';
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
    final Iterable<Entry> entries = ref.read(workspaceProvider).entries.where((e) => e.id == widget.itemId);
    final dynamic preferred = selected.isNotEmpty ? selected : entries.firstOrNull?.data['schoolPortal'];
    final options = [...?value['schools'] as List?];
    selected = preferred is String && options.any((s) => s['portal'] == preferred) ? preferred : value['portal'] as String? ?? '';
    portal.text = selected;
  }

  Future<void> run(Future<void> Function() action) async {
    if (working) {
      return;
    }
    setState(() {
      working = true;
      notice = '';
      reconnectPortal = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        reconnectPortal = e is ApiException ? e.reconnectPortal : null;
        notice = e is ApiException ? e.message : message(e);
        comparison = {};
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

  Future<void> helpWithJournal(String school) async {
    if (await reconnectTeacher(context, ref.read(workspaceProvider), school) && mounted) {
      await run(() async {
        await loadStatus();
        if (mounted && widget.itemId != null) {
          await exchange();
        }
      });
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

  Future<void> categoryAction(int index, {bool apply = false}) async {
    final blocks = comparison['categories'] as List;
    final Json result = await request('integrations/teacher', {
      'action': apply ? 'categorySet' : 'categoryChoices',
      'itemId': widget.itemId,
      'key': comparison['key'],
      'blocks': blocks,
      'index': index,
      if (apply) 'value': selectedType,
    });
    if (!mounted) {
      return;
    }
    if (apply) {
      selectedBlock = -1;
      if (result['confirmed'] != true) {
        throw FormatException(translations.school.categoryNotConfirmed);
      }
      await exchange();
      notice = translations.school.categoryConfirmed;
    } else {
      final Workspace w = ref.read(workspaceProvider);
      final Map<dynamic, dynamic> drafts = w.store.get(session.scope, widget.itemId!)?.data['categoryDrafts'] as Map? ?? {};
      final dynamic block = blocks[index];
      final dynamic preferred = drafts[block['key']] ?? (blocks.length == 1 ? drafts['single'] : null);
      comparison['key'] = result['key'];
      typeOptions = (result['options'] as List).whereType<String>().toList();
      selectedType = typeOptions.contains(preferred) ? preferred as String : block['name'] as String;
      selectedBlock = index;
    }
  }

  Future<void> exchange([String? field]) async {
    selectedBlock = -1;
    final Workspace w = ref.read(workspaceProvider);
    await w.sync();
    if (!mounted) {
      return;
    }
    if (w.session != session ||
        w.entries.any(
          (e) => e.id == widget.itemId && (e.dirty || e.conflict != null),
        )) {
      throw FormatException(
        translations.school.syncBeforeCompare,
      );
    }
    final bool whole = field != null && comparison['fields']?[field]?['whole'] == true;
    if (whole &&
        !await confirmAction(
          context,
          title: translations.school.publishAllTitle,
          text: translations.school.publishAllDescription,
          confirm: translations.school.publish,
          destructive: false,
        )) {
      return;
    }
    final Json result = await request('integrations/teacher', {
      'publishWholeJournal': whole,
      'itemId': widget.itemId,
      'action': field == null ? 'read' : 'write',
      if (field != null) ...{
        'field': field,
        'key': comparison['key'],
        'expected': comparison['remote'][field],
        'value': comparison['fields'][field]['value'],
      },
    });
    if (!mounted) {
      return;
    }
    comparison = result;
    if (result['published'] == true) {
      notice = translations.school.publishConfirmed;
    }
    await w.sync();
  }

  /// Changes the way the teacher links their account, unless a request is running.
  void chooseMethod(String choice) {
    if (working) {
      return;
    }
    setState(() {
      resetPair();
      notice = '';
      method = choice;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool readOnly = journalIsReadOnly(comparison['journalAccess']);
    final bool missing = comparison['journalMissing'] == true;
    final List<Map<dynamic, dynamic>> blocks = (comparison['categories'] as List<dynamic>? ?? []).whereType<Map<dynamic, dynamic>>().toList();
    final List<Map<dynamic, dynamic>> schools = (state['schools'] as List<dynamic>? ?? []).whereType<Map<dynamic, dynamic>>().toList();
    final bool linked = schools.any((s) => s['portal'] == selected);
    final options = schools;
    final String label = schools.where((s) => s['portal'] == selected).firstOrNull?['label'] as String? ?? '';
    final bool enabled = !working && state['native'] == true;
    final bool showModes = !linked || renewing || reconnectPortal != null;
    return SubPage(
      title: widget.itemId == null ? 'PRONOTE' : translations.school.journalTitle,
      children: [
        if (widget.itemId != null) ...[
          if (label.isNotEmpty) ...[
            Text(label, style: display.copyWith(fontSize: 22, color: context.palette.espresso)),
            const SizedBox(height: 12),
          ],
          if (linked) ...[
            FButton(
              onPress: enabled ? () => run(exchange) : null,
              prefix: const Icon(FLucideIcons.download),
              child: Text(translations.school.readLesson),
            ),
            const SizedBox(height: 12),
            if (readOnly)
              FAlert(
                icon: const Icon(FLucideIcons.lock),
                title: Text(translations.school.journalReadOnly),
                subtitle: Text(
                  translations.school.journalReadOnlyHint,
                ),
              )
            else if (missing)
              Text(translations.school.journalMissing)
            else if (comparison['connectPortal'] case final String school) ...[
              Text(
                translations.school.linkToEdit,
              ),
              const SizedBox(height: 8),
              FButton(
                variant: FButtonVariant.outline,
                onPress: working ? null : () => helpWithJournal(school),
                prefix: const Icon(FLucideIcons.link2),
                child: Text(translations.school.linkTeacherAccountShort),
              ),
            ],
            for (final (index, block) in blocks.indexed) ...[
              const SizedBox(height: 12),
              _CategoryPanel(
                index: index,
                block: block,
                editing: selectedBlock == index,
                typeOptions: typeOptions,
                selectedType: selectedType,
                working: working,
                canChange: !readOnly && comparison['provider'] == 'device' && blocks.where((b) => b['key'] == block['key']).length == 1,
                onTypeChanged: (value) => setState(() => selectedType = value),
                onSave: () => run(() => categoryAction(index, apply: true)),
                onChange: () => run(() => categoryAction(index)),
              ),
            ],
            for (final field in ['content', 'homework'])
              if (!missing && comparison['fields']?[field] != null) ...[
                const SizedBox(height: 12),
                _FieldPanel(
                  field: field,
                  comparison: comparison,
                  readOnly: readOnly,
                  onPublish: enabled ? () => run(() => exchange(field)) : null,
                ),
              ],
          ],
          const SizedBox(height: 12),
          FButton(
            variant: FButtonVariant.ghost,
            prefix: const Icon(FLucideIcons.school),
            onPress: working
                ? null
                : () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TeacherPortal()),
                    );
                    if (mounted) {
                      await run(loadStatus);
                    }
                  },
            child: Text(translations.school.schools),
          ),
        ],
        if (widget.itemId == null && (state['native'] == true)) ...[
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
                  comparison = {};
                }),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (linked)
            _LinkedAccount(
              label: label,
              showModes: showModes,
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
              entPortals: (state['entPortals'] as List?)?.whereType<Json>().toList() ?? const [],
              onMethod: chooseMethod,
              onPair: () => run(pair),
              onChooseQr: (camera) => run(() => chooseQr(camera)),
              onOpenPortal: (url) => run(() => openSchoolPortal(url)),
            ),
        ],
        if (!working && state['native'] != true)
          FAlert(
            icon: const Icon(FLucideIcons.info),
            title: Text(
              translations.school.teacherUnavailable,
            ),
          ),
        if (working) ...[const SizedBox(height: 16), const FProgress()],
        if (notice.isNotEmpty) ...[
          const SizedBox(height: 16),
          FAlert(icon: const Icon(FLucideIcons.info), title: Text(notice)),
        ],
        if (reconnectPortal case final String school) ...[
          const SizedBox(height: 12),
          FButton(
            variant: FButtonVariant.outline,
            onPress: working ? null : () => helpWithJournal(school),
            prefix: const Icon(FLucideIcons.rotateCw),
            child: Text(translations.common.renewConnection),
          ),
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
    padding: const EdgeInsets.only(bottom: 12),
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

/// A content of the lesson with its PRONOTE type, and how to change it.
class _CategoryPanel extends StatelessWidget {
  /// Creates the panel of the content at [index].
  const _CategoryPanel({
    required this.index,
    required this.block,
    required this.editing,
    required this.typeOptions,
    required this.selectedType,
    required this.working,
    required this.canChange,
    required this.onTypeChanged,
    required this.onSave,
    required this.onChange,
  });

  /// Position of the content in the lesson.
  final int index;

  /// Content and its current type.
  final Map<dynamic, dynamic> block;

  /// Whether the type of this content is being changed.
  final bool editing;

  /// Types offered by PRONOTE.
  final List<String> typeOptions;

  /// Type chosen in the select.
  final String? selectedType;

  /// Whether a request is running.
  final bool working;

  /// Whether the type of this content can be changed from the phone.
  final bool canChange;

  /// Called with the type chosen in the select.
  final ValueChanged<String?> onTypeChanged;

  /// Saves the chosen type in PRONOTE.
  final VoidCallback onSave;

  /// Starts changing the type.
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) => PaperPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          (block['title'] == '' ? translations.common.contentNumber(index: index + 1) : block['title']) as String,
          style: display.copyWith(fontSize: 20, color: context.palette.espresso),
        ),
        Text(
          translations.school.contentCategory(block: block['name'] as Object),
          style: TextStyle(color: context.palette.muted),
        ),
        if (editing) ...[
          const SizedBox(height: 12),
          FSelect<String>(
            key: ValueKey(('type', index)),
            label: Text(translations.school.pronoteCategory),
            enabled: !working,
            items: {
              for (final name in typeOptions) name: name,
            },
            control: FSelectControl.managed(
              initial: typeOptions.contains(selectedType) ? selectedType : null,
              onChange: onTypeChanged,
            ),
          ),
          const SizedBox(height: 12),
          FButton(
            variant: FButtonVariant.outline,
            onPress: working || !typeOptions.contains(selectedType) || selectedType == block['name'] ? null : onSave,
            child: Text(translations.school.saveCategory),
          ),
        ] else if (canChange) ...[
          const SizedBox(height: 12),
          FButton(
            variant: FButtonVariant.outline,
            onPress: working ? null : onChange,
            child: Text(translations.school.changeCategory),
          ),
        ],
      ],
    ),
  );
}

/// The content or the homework of the lesson, compared between PRONOTE and Café Latte.
class _FieldPanel extends StatelessWidget {
  /// Creates the comparison of [field].
  const _FieldPanel({
    required this.field,
    required this.comparison,
    required this.readOnly,
    required this.onPublish,
  });

  /// Compared field: `content` or `homework`.
  final String field;

  /// Comparison returned by the server.
  final Json comparison;

  /// Whether PRONOTE refuses edits for this lesson.
  final bool readOnly;

  /// Publishes the Café Latte version, or null while it cannot be published.
  final VoidCallback? onPublish;

  @override
  Widget build(BuildContext context) {
    final dynamic state = comparison['fields'][field]['state'];
    return PaperPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Text(
            field == 'content' ? translations.common.lessonContent : translations.common.homework,
            style: display.copyWith(fontSize: 20, color: context.palette.espresso),
          ),
          Text(
            comparison['fields'][field]['reason'] as String? ??
                {
                  'published': translations.school.timetableUpToDate,
                  'unpublished': translations.school.timetableEmpty,
                  'localDraft': readOnly ? translations.school.keptInCafeLatte : translations.school.keptLocally,
                  'pulled': translations.school.imported,
                  'equal': translations.school.upToDate,
                  'unavailable': translations.school.fieldUnavailable,
                  'nativeManual': translations.school.usePronote,
                  'write': translations.school.ready,
                  'conflict': translations.school.twoVersions,
                }[state] ??
                '',
            style: TextStyle(color: context.palette.muted),
          ),
          if (['write', 'conflict', 'localDraft'].contains(state))
            for (final (name, side) in [
              ('PRONOTE', 'remote'),
              (translations.common.appName, 'local'),
            ])
              PaperPanel(
                color: context.palette.paper,
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: context.palette.espresso,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text('${comparison[side][field] ?? ''}'),
                  ],
                ),
              ),
          if (comparison['provider'] == 'device' && state == 'write')
            Text(
              [
                if (comparison['publication'] != null) translations.school.publicationKept(publication: comparison['publication'] as Object) else translations.school.publicationToday,
                if (field == 'homework' && comparison['nextDue'] != null) translations.school.nextDue(nextDue: comparison['nextDue'] as Object),
              ].join(' '),
              style: TextStyle(color: context.palette.muted),
            ),
          if (state == 'write')
            FButton(
              onPress: onPublish,
              prefix: const Icon(FLucideIcons.upload),
              child: Text(translations.school.publishToPronote),
            ),
        ],
      ),
    );
  }
}

/// The linked account, as the identity card of the web PRONOTE page.
class _LinkedAccount extends StatelessWidget {
  /// Creates the card of the account named [label].
  const _LinkedAccount({
    required this.label,
    required this.showModes,
    required this.renewing,
    required this.onRefresh,
    required this.onToggleModes,
    required this.onUnlink,
  });

  /// Name of the linked account.
  final String label;

  /// Whether the ways to link the account are shown below.
  final bool showModes;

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
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(FLucideIcons.circleUser, color: context.palette.espresso, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: context.palette.espresso,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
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
      const SizedBox(height: 12),
      if (!showModes) ...[
        FButton(
          onPress: onRefresh,
          prefix: const Icon(FLucideIcons.refreshCw),
          child: Text(translations.school.refreshCourses),
        ),
        const SizedBox(height: 8),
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
              child: Text(
                renewing ? translations.school.hideModes : translations.common.renewConnection,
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

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(height: linked ? 18 : 0),
      Text(
        translations.school.linkHint,
        style: TextStyle(color: context.palette.muted),
      ),
      const SizedBox(height: 12),
      Text(
        translations.school.mode,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      Segmented<String>(
        label: translations.school.mode,
        values: {
          'qr': translations.school.qrCode,
          'password': translations.school.username,
        },
        value: method,
        onChanged: onMethod,
      ),
      const SizedBox(height: 16),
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
      ] else ...[
        if (method != 'qr' && !linked)
          _PortalField(
            controller: portal,
            label: translations.school.portal,
            hint: '0000001A',
          ),
        if (method == 'qr') ...[
          if (qr case final Json qr) ...[
            FAlert(
              icon: const Icon(FLucideIcons.qrCode),
              title: Text(
                translations.school.qrRead(host: Uri.parse(qr['url'] as String).host),
              ),
            ),
            const SizedBox(height: 12),
            _PortalField(
              controller: temporary,
              label: translations.school.qrCodeLabel,
              obscure: true,
              maxLength: 4,
              keyboard: TextInputType.number,
            ),
          ],
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: FButton(
                  variant: qr == null ? FButtonVariant.primary : FButtonVariant.outline,
                  onPress: working ? null : () => onChooseQr(true),
                  prefix: const Icon(FLucideIcons.scanQrCode),
                  child: Text(translations.common.scanQr),
                ),
              ),
              Expanded(
                child: FButton(
                  variant: FButtonVariant.outline,
                  onPress: working ? null : () => onChooseQr(false),
                  prefix: const Icon(FLucideIcons.image),
                  child: Text(translations.school.import),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
          const SizedBox(height: 12),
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
            child: Text(translations.school.linkTeacherAccount),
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
          spacing: 12,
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
                child: Text(entUrl.isEmpty ? translations.school.openTeacherPortal : translations.school.openEnt),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
