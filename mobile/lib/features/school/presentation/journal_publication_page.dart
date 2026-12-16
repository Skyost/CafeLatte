import 'package:cafe_latte/core/network/api_exception.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/service_panel.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/journal/data/journal_conflict.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/school/domain/journal_publication.dart';
import 'package:cafe_latte/features/school/presentation/teacher_reconnect.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

/// Publishes a saved lesson in PRONOTE as soon as it opens, then shows what changed.
class JournalPublicationPage extends ConsumerStatefulWidget {
  /// Creates the publication page of the lesson [itemId].
  const JournalPublicationPage({
    super.key,
    required this.itemId,
  });

  /// Lesson to publish.
  final String itemId;

  @override
  ConsumerState<JournalPublicationPage> createState() => _JournalPublicationPageState();
}

class _JournalPublicationPageState extends ConsumerState<JournalPublicationPage> {
  /// Account the publication was started from.
  late final Session session;

  /// Result of the last publication.
  PublicationOutcome? outcome;

  /// Step running, or null when nothing runs.
  PublicationStep? step;

  /// Two versions to choose from, when the lesson changed on both sides.
  JournalConflict? conflict;

  /// Whether a request runs, true from the start as the publication begins once the page is shown.
  bool working = true;

  /// Error of the last attempt.
  String notice = '';

  /// School whose connection must be renewed after a failure.
  String? reconnectPortal;

  @override
  void initState() {
    super.initState();
    session = ref.read(workspaceProvider).session!;
    WidgetsBinding.instance.addPostFrameCallback((_) => run());
  }

  /// Calls the server within the account the page was opened from.
  Future<Json> request(String path, [Json? body]) {
    final Workspace workspace = ref.read(workspaceProvider);
    if (workspace.session != session) {
      throw StateError(translations.school.accountChanged);
    }
    return workspace.api.call(
      session.origin,
      path,
      token: session.token,
      method: body == null ? 'GET' : 'POST',
      body: body,
    );
  }

  /// Publishes again, unless a request runs.
  Future<void> publish() async {
    if (working) {
      return;
    }
    setState(() {
      working = true;
      step = PublicationStep.read;
      notice = '';
      reconnectPortal = null;
      conflict = null;
    });
    await run();
  }

  /// Sends the lesson to the server, then publishes it in PRONOTE.
  Future<void> run() async {
    try {
      final Workspace workspace = ref.read(workspaceProvider);
      await workspace.sync();
      final Entry? entry = workspace.entries.where((e) => e.id == widget.itemId).firstOrNull;
      if (workspace.session != session || entry == null || entry.dirty || entry.conflict != null) {
        throw StateError(translations.school.syncBeforePublishing);
      }
      final PublicationOutcome result = await publishLesson(
        request: (body) => request('integrations/teacher', body),
        itemId: widget.itemId,
        requireAutomaticVisibility: entry.data['publicationDate'] == null && entry.data['publicationMode'] != 'immediate',
        drafts: entry.data['categoryDrafts'] as Map? ?? {},
        confirmWhole: () => confirmAction(
          context,
          title: translations.school.publishAllTitle,
          text: translations.school.publishAllDescription,
          confirm: translations.school.publishAll,
          destructive: false,
        ),
        progress: (current) {
          if (mounted) {
            setState(() => step = current);
          }
        },
      );
      JournalConflict? found;
      if (journalFields.any((field) => result.stateOf(field) == 'conflict')) {
        final Json list = await request('integrations/journal/conflicts');
        found = [
          for (final row in list['conflicts'] as List? ?? []) JournalConflict.fromJson(row as Json),
        ].where((c) => c.itemId == widget.itemId).firstOrNull;
      }
      outcome = result;
      conflict = found;
      if (result.writeError case final Object error) {
        notice = message(error);
        reconnectPortal = error is ApiException ? error.reconnectPortal : null;
      }
      // The read may have imported changes from PRONOTE into the lesson.
      await workspace.sync();
    } catch (error) {
      outcome = null;
      reconnectPortal = error is ApiException ? error.reconnectPortal : null;
      notice = message(error);
    } finally {
      if (mounted) {
        setState(() {
          working = false;
          step = null;
        });
      }
    }
  }

  /// Keeps one of the two versions, then publishes again.
  Future<void> keep({required bool remote}) async {
    final JournalConflict? current = conflict;
    if (current == null || working) {
      return;
    }
    setState(() {
      working = true;
      notice = '';
    });
    try {
      await ref.read(workspaceProvider).resolveJournal(current, useRemote: remote);
    } catch (error) {
      notice = message(error);
      return;
    } finally {
      if (mounted) {
        setState(() => working = false);
      }
    }
    await publish();
  }

  /// Opens the PRONOTE connection of [portal], then publishes again once it is renewed.
  Future<void> reconnect(String portal) async {
    if (await reconnectTeacher(context, ref.read(workspaceProvider), portal) && mounted) {
      await publish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final PublicationOutcome? result = outcome;
    final Json reply = result?.reply ?? {};
    final bool readOnly = journalIsReadOnly(reply['journalAccess']);
    final bool missing = reply['journalMissing'] == true;
    final Object? connectPortal = reply['connectPortal'];
    final List<String> conflicting = journalFields.where((field) => result?.stateOf(field) == 'conflict').toList();
    final List<String> fields = journalFields.where((field) => result?.stateOf(field) != null).toList();
    final bool allDone = fields.isNotEmpty && result!.unknownTypes.isEmpty && fields.every((field) => ['published', 'equal', 'pulled'].contains(result.stateOf(field)));
    final String summary = switch (result) {
      null => '',
      _ when readOnly || missing || connectPortal is String || conflicting.isNotEmpty => '',
      PublicationOutcome(declined: true) => translations.school.declined,
      PublicationOutcome(:final published) when published.isNotEmpty => allDone ? translations.school.lessonPublished : translations.school.publicationPartial,
      _ when allDone && (reply['provider'] != 'device' || (reply['publication'] == null && reply['automaticPublication'] != true)) => translations.school.publicationNotConfirmed,
      _ when allDone => translations.school.alreadyPublished,
      _ => '',
    };
    final Entry? entry = ref.watch(workspaceProvider).entries.where((e) => e.id == widget.itemId).firstOrNull;
    return SubPage(
      title: translations.school.publishToPronote,
      children: [
        if (entry != null) ...[
          Text(
            [entry.timetableTitle, entry.data['group']].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
            style: display.copyWith(fontSize: LatteTextSize.title, color: context.palette.espresso),
          ),
          const SizedBox(height: LatteSpace.md),
        ],
        if (working) ...[
          Text(
            switch (step) {
              PublicationStep.read => translations.school.stepRead,
              PublicationStep.type => translations.school.stepType,
              PublicationStep.content => translations.school.stepContent,
              PublicationStep.homework => translations.school.stepHomework,
              null => translations.school.stepChoice,
            },
            style: TextStyle(color: context.palette.muted),
          ),
          const SizedBox(height: LatteSpace.md),
          const FProgress(),
        ] else if (result != null) ...[
          if (readOnly)
            NotebookAlert(translations.school.journalReadOnlyHint, title: translations.school.journalReadOnly, icon: FLucideIcons.lock)
          else if (missing)
            Text(translations.school.journalMissing)
          else if (connectPortal is String) ...[
            Text(translations.school.linkToPublish),
            const SizedBox(height: LatteSpace.sm),
            FButton(
              variant: FButtonVariant.outline,
              onPress: () => reconnect(connectPortal),
              prefix: const Icon(FLucideIcons.link2),
              child: Text(translations.school.linkTeacherAccountShort),
            ),
          ],
          if (!missing && fields.isNotEmpty) ...[
            const SizedBox(height: LatteSpace.md),
            PaperPanel(
              child: Column(
                spacing: 12,
                children: [
                  for (final field in fields) _FieldStatus(field: field, outcome: result),
                ],
              ),
            ),
          ],
          if (result.types.isNotEmpty) ...[
            const SizedBox(height: LatteSpace.md),
            Text(translations.school.typesChanged(types: result.types.join(', '))),
          ],
          for (final name in result.unknownTypes) ...[
            const SizedBox(height: LatteSpace.md),
            Text(translations.school.unknownType(type: name)),
          ],
          if (reply['automaticPublication'] == true && conflicting.isEmpty) ...[
            const SizedBox(height: LatteSpace.md),
            Text(translations.school.automaticPublication, style: TextStyle(color: context.palette.muted)),
          ],
          if (reply['publication'] case final String publication when result.published.isNotEmpty) ...[
            const SizedBox(height: LatteSpace.md),
            Text(
              translations.school.publicationDate(publication: publication),
              style: TextStyle(color: context.palette.muted),
            ),
          ],
          if (conflicting.isNotEmpty) ...[
            const SizedBox(height: LatteSpace.lg),
            _ConflictChoice(
              fields: conflicting,
              conflict: conflict,
              reply: reply,
              onKeep: (remote) => keep(remote: remote),
            ),
          ],
        ],
        if (!working && (notice.isNotEmpty || reconnectPortal != null)) ...[
          const SizedBox(height: LatteSpace.lg),
          ServicePanel(
            title: translations.school.publicationInterrupted,
            icon: FLucideIcons.bookOpen,
            message: notice.isEmpty ? null : notice,
            actions: [
              if (reconnectPortal case final String portal) (label: translations.common.renewConnection, onPress: () => reconnect(portal)),
              (label: translations.common.retry, onPress: publish),
            ],
          ),
        ] else if (!working) ...[
          if (summary.isNotEmpty) ...[
            const SizedBox(height: LatteSpace.lg),
            NotebookAlert(summary, icon: FLucideIcons.check),
          ],
          if (result?.declined == true || result?.unknownTypes.isNotEmpty == true) ...[
            const SizedBox(height: LatteSpace.md),
            FButton(
              variant: .ghost,
              onPress: publish,
              prefix: const Icon(FLucideIcons.rotateCw),
              child: Text(translations.common.retry),
            ),
          ],
        ],
      ],
    );
  }
}

/// What happened to one section of the journal.
class _FieldStatus extends StatelessWidget {
  /// Creates the status of [field].
  const _FieldStatus({
    required this.field,
    required this.outcome,
  });

  /// Section shown: `content` or `homework`.
  final String field;

  /// Result of the publication.
  final PublicationOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final String? state = outcome.stateOf(field);
    final bool done = ['published', 'equal', 'pulled'].contains(state);
    final bool sent = done && outcome.published.contains(field);
    final Object? reason = (outcome.reply['fields'] as Map?)?[field]?['reason'];
    return Row(
      crossAxisAlignment: .start,
      spacing: 10,
      children: [
        Icon(
          done
              ? FLucideIcons.check
              : state == 'conflict'
              ? FLucideIcons.circleAlert
              : FLucideIcons.minus,
          size: 18,
          color: done ? context.palette.crema : context.palette.muted,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Text(
                field == 'content' ? translations.common.lessonContent : translations.common.homework,
                style: TextStyle(color: context.palette.espresso, fontWeight: .w700),
              ),
              Text(
                sent
                    ? translations.school.published
                    : reason is String
                    ? reason
                    : switch (state) {
                        'published' || 'equal' => translations.school.upToDate,
                        'pulled' => translations.school.imported,
                        'write' => translations.school.notPublished,
                        'conflict' => translations.school.bothChanged,
                        'localDraft' => translations.school.keptInCafeLatte,
                        'unpublished' => translations.school.nothingPublished,
                        'nativeManual' => translations.school.usePronote,
                        _ => translations.school.fieldUnavailable,
                      },
                style: TextStyle(color: context.palette.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The two versions of a lesson changed on both sides, and the choice between them.
class _ConflictChoice extends StatelessWidget {
  /// Creates the choice between the versions of [fields].
  const _ConflictChoice({
    required this.fields,
    required this.conflict,
    required this.reply,
    required this.onKeep,
  });

  /// Sections changed on both sides.
  final List<String> fields;

  /// Conflict to resolve, or null when it could not be found.
  final JournalConflict? conflict;

  /// Last reply of the server, used to show the versions when the conflict is missing.
  final Json reply;

  /// Called with true to keep PRONOTE's version, false to keep the Café Latte one.
  final ValueChanged<bool> onKeep;

  @override
  Widget build(BuildContext context) => PaperPanel(
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        Text(
          translations.school.conflictTitle,
          style: display.copyWith(fontSize: LatteTextSize.title, color: context.palette.espresso),
        ),
        Text(translations.school.conflictHint, style: TextStyle(color: context.palette.muted)),
        for (final field in fields)
          for (final (name, version) in [
            ('PRONOTE', conflict?.remote ?? reply['remote'] as Map?),
            (translations.common.appName, conflict?.local ?? reply['local'] as Map?),
          ])
            VersionPanel(
              title: "$name · ${field == 'content' ? translations.common.lessonContent : translations.common.homework}",
              padding: const .all(LatteSpace.md),
              children: [
                Text(switch (version?[field]) {
                  final String text when text.isNotEmpty => text,
                  _ => translations.school.empty,
                }),
              ],
            ),
        if (conflict != null) ...[
          FButton(
            variant: FButtonVariant.outline,
            onPress: () => onKeep(true),
            child: Flexible(child: Text(translations.school.keepPronote, textAlign: .center)),
          ),
          FButton(
            onPress: () => onKeep(false),
            child: Flexible(child: Text(translations.school.keepMine, textAlign: .center)),
          ),
        ] else
          Text(translations.school.conflictInAccount),
      ],
    ),
  );
}
