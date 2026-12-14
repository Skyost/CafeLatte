import 'dart:convert';

import 'package:cafe_latte/core/network/api_exception.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/progress_dialog.dart';
import 'package:cafe_latte/features/notebook/data/lesson_parts.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/school/data/document_library.dart';
import 'package:cafe_latte/features/school/presentation/document_library_page.dart';
import 'package:cafe_latte/features/school/presentation/teacher_reconnect.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialPageRoute, MaterialType;
import 'package:url_launcher/url_launcher.dart';

/// Opens the rich text of a lesson, or its plain-text content for older entries.
q.QuillController lessonController(Json data) {
  final String content = data['content'] as String? ?? '';
  final dynamic ops = data['contentOps'];
  q.Document doc = q.Document.fromJson([
    {'insert': '$content\n'},
  ]);
  if (ops is List) {
    final q.Document formatted = q.Document.fromJson(ops);
    if (formatted.toPlainText() == '$content\n') {
      doc = formatted;
    }
  }
  return q.QuillController(
    document: doc,
    selection: const TextSelection.collapsed(offset: 0),
  );
}

/// Rich text editor of a lesson's content.
class LessonBodyEditor extends StatelessWidget {
  /// Creates the editor for [controller].
  const LessonBodyEditor({super.key, required this.controller});

  /// Content being edited.
  final q.QuillController controller;
  @override
  Widget build(BuildContext context) {
    final List<(IconData, String, q.Attribute<Object?>)> formats = [
      (FLucideIcons.bold, translations.editor.bold, q.Attribute.bold),
      (FLucideIcons.italic, translations.editor.italic, q.Attribute.italic),
      (FLucideIcons.underline, translations.editor.underline, q.Attribute.underline),
      (FLucideIcons.strikethrough, translations.editor.strike, q.Attribute.strikeThrough),
      (FLucideIcons.superscript, translations.editor.superscript, q.Attribute.superscript),
      (FLucideIcons.subscript, translations.editor.subscript, q.Attribute.subscript),
      (FLucideIcons.heading2, translations.editor.heading, q.Attribute.h2),
      (FLucideIcons.list, translations.editor.bulletList, q.Attribute.ul),
      (FLucideIcons.listOrdered, translations.editor.numberedList, q.Attribute.ol),
    ];
    // One bordered field: the formatting bar sits on top of the text, as in the web editor.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.page,
        border: Border.all(color: context.palette.line),
        borderRadius: BorderRadius.circular(LatteRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!controller.readOnly)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: context.palette.line)),
              ),
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(LatteSpace.xs),
                  child: Row(
                    children: [
                      for (final (icon, name, attr) in formats)
                        Builder(
                          builder: (context) {
                            final bool active = controller.getSelectionStyle().attributes[attr.key]?.value == attr.value;
                            return FTooltip(
                              tipBuilder: (context, _) => Text(name),
                              child: FButton.icon(
                                variant: active ? FButtonVariant.secondary : FButtonVariant.ghost,
                                size: FButtonSizeVariant.sm,
                                semanticsLabel: name,
                                selected: active,
                                onPress: () => controller.formatSelection(
                                  active ? q.Attribute.clone(attr, null) : attr,
                                ),
                                child: Icon(icon),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          Material(
            type: MaterialType.transparency,
            child: q.QuillEditor.basic(
              controller: controller,
              config: q.QuillEditorConfig(
                padding: const EdgeInsets.all(LatteSpace.md),
                minHeight: 120,
                scrollable: false,
                enableInteractiveSelection: true,
                placeholder: translations.editor.lessonPlaceholder,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Documents and links attached to a lesson.
class LessonFiles extends StatefulWidget {
  /// Creates the attachment list.
  const LessonFiles({
    super.key,
    required this.rows,
    required this.loadLibrary,
    required this.workspace,
    this.itemId,
    this.heading,
    this.readOnly = false,
    required this.onBusy,
  });

  /// Section title when these documents belong to a homework assignment.
  final String? heading;

  /// Reads the shared provider catalogue when this lesson is linked.
  final LibraryAccess? loadLibrary;

  /// Attachments, edited in place.
  final List<LessonFile> rows;

  /// Entry the attachments belong to, used to open PRONOTE documents.
  final String? itemId;

  /// Whether attachments can only be opened.
  final bool readOnly;

  /// Notebook used to read and send files.
  final Workspace workspace;

  /// Called when a file transfer starts or ends.
  final ValueChanged<bool> onBusy;
  @override
  State<LessonFiles> createState() => _LessonFilesState();
}

class _LessonFilesState extends State<LessonFiles> {
  bool busy = false;
  String? reconnectPortal;
  Future<void> run(Future<void> Function() task) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    widget.onBusy(true);
    try {
      await task();
    } catch (e) {
      if (e is ApiException) {
        reconnectPortal = e.reconnectPortal;
      }
      if (mounted) {
        feedback(context, e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
        widget.onBusy(false);
      }
    }
  }

  /// Offers the school catalogue for linked lessons and keeps device and URL entry available offline.
  Future<void> choose({required bool links}) async {
    final Workspace workspace = widget.workspace;
    final Session? session = workspace.session;
    if (session == null) {
      return;
    }
    final LibraryAccess? load = widget.loadLibrary;
    if (load != null) {
      final List<LessonFile>? selection = await Navigator.push<List<LessonFile>>(
        context,
        MaterialPageRoute(
          builder: (_) => DocumentLibraryPage(links: links, load: load, selected: widget.rows),
        ),
      );
      if (!mounted || workspace.session != session || selection == null) {
        return;
      }
      if (selection.isNotEmpty) {
        setState(() => widget.rows.addAll(selection));
        return;
      }
    }
    if (links) {
      setState(() => widget.rows.add(LessonFile({'label': '', 'url': ''})));
    } else {
      await pick();
    }
  }

  Future<void> pick([int? i]) async {
    final Workspace w = widget.workspace;
    final Session session = w.session!;
    final List<PlatformFile> files = i == null ? await FilePicker.pickFiles() : [?await FilePicker.pickFile()];
    if (files.isEmpty || !mounted || w.session != session) {
      return;
    }
    if (i == null && widget.rows.length + files.length > 100) {
      throw FormatException(translations.editor.tooManyDocuments);
    }
    final List<LessonFile> selected = [];
    for (final PlatformFile file in files) {
      if ((await file.length() ?? 0) > 8 * 1024 * 1024) {
        throw FormatException(translations.editor.fileTooLarge);
      }
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.length > 8 * 1024 * 1024) {
        throw FormatException(translations.editor.fileTooLarge);
      }
      if (bytes.isEmpty) {
        throw FormatException(translations.editor.emptyFile);
      }
      if (!mounted || w.session != session) {
        return;
      }
      final String id = sha256.convert(bytes).toString();
      w.store.cacheFile(session.scope, id, bytes);
      selected.add(LessonFile({'label': file.name, 'fileId': id}));
    }
    if (i == null) {
      widget.rows.addAll(selected);
    } else {
      widget.rows[i] = selected.single;
    }
  }

  Future<void> openLink(String address) async {
    final Uri? uri = Uri.tryParse(address);
    if (uri == null || !{'http', 'https'}.contains(uri.scheme) || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      throw FormatException(translations.common.invalidUrl);
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw FormatException(translations.editor.openFailed);
    }
  }

  Future<void> open(LessonFile row) async {
    final Workspace w = widget.workspace;
    final Session session = w.session!;
    reconnectPortal = null;
    if (row.url != null) {
      return openLink(row.url!);
    }
    Uint8List? bytes;
    String name = row.label;
    if (row.providerName != null) {
      if (session.local || widget.itemId == null) {
        throw FormatException(
          translations.editor.openInTeacherSpace,
        );
      }
      final Json result = await runWithProgress(
        context,
        label: translations.editor.openingDocument,
        task: () => w.api.call(
          session.origin,
          'integrations/teacher',
          token: session.token,
          method: 'POST',
          body: {
            'action': 'resource',
            'itemId': widget.itemId,
            'name': row.providerName,
            'libraryId': ?row.libraryId,
          },
        ),
      );
      if (!mounted || w.session != session) {
        return;
      }
      if (result['url'] is String) {
        return openLink(result['url'] as String);
      }
      if (result['bytes'] == null) {
        throw FormatException(translations.editor.documentNotSent);
      }
      bytes = base64Decode(result['bytes'] as String);
      name = (result['name'] ?? name) as String;
    } else {
      final String id = row.fileId!;
      bytes = w.store.fileBytes(session.scope, id);
      if (bytes == null && !session.local) {
        final Json result = await runWithProgress(
          context,
          label: translations.editor.openingDocument,
          task: () => w.api.call(
            session.origin,
            'files/$id',
            token: session.token,
          ),
        );
        bytes = base64Decode(result['bytes'] as String);
        w.store.cacheFile(session.scope, id, bytes, sent: true);
      }
    }
    if (bytes == null) {
      throw FormatException(
        translations.editor.documentUnavailable,
      );
    }
    if (mounted && w.session == session) {
      await FilePicker.saveFile(
        fileName: name.replaceAll(RegExp(r'[/\\]'), '_'),
        bytes: bytes,
      );
    }
  }

  /// Opens [row] unless a transfer runs or its link is empty.
  Future<void> Function()? openAction(LessonFile row) => busy || row.url == '' ? null : () => run(() => open(row));

  /// Replaces the document of [row] by an empty link.
  void useLink(LessonFile row) => setState(
    () => widget.rows[widget.rows.indexOf(row)] = LessonFile({
      'label': row.label,
      'url': '',
    }),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionLabel(text: widget.heading ?? translations.editor.documents),
      if (reconnectPortal case final String school) ...[
        NotebookAlert(translations.editor.pronoteReconnectDocument, title: translations.common.pronoteReconnect, icon: FLucideIcons.triangleAlert),
        const SizedBox(height: LatteSpace.sm),
        FButton(
          variant: FButtonVariant.outline,
          onPress: busy
              ? null
              : () => run(() async {
                  final bool restored = await reconnectTeacher(
                    context,
                    widget.workspace,
                    school,
                  );
                  if (context.mounted && restored) {
                    reconnectPortal = null;
                    feedback(
                      context,
                      translations.editor.reconnectedDocument,
                    );
                  }
                }),
          prefix: const Icon(FLucideIcons.rotateCw),
          child: Text(translations.common.renewConnection),
        ),
        const SizedBox(height: LatteSpace.md),
      ],
      if (widget.readOnly && widget.rows.isNotEmpty)
        FTileGroup(
          children: [
            for (final row in widget.rows) _ReadOnlyDocument(row: row, onOpen: openAction(row)),
          ],
        )
      else
        for (final row in widget.rows)
          _EditableDocument(
            key: ObjectKey(row),
            row: row,
            busy: busy,
            onOpen: openAction(row),
            onRemove: () => setState(() => widget.rows.remove(row)),
            onUrlChanged: () => setState(() {}),
            onReplaceWithFile: () => run(() => pick(widget.rows.indexOf(row))),
            onReplaceWithLink: () => useLink(row),
          ),
      if (widget.readOnly && widget.rows.isEmpty) Text(translations.editor.noDocument, style: TextStyle(color: context.palette.muted)),
      if (!widget.readOnly)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FButton(
              variant: FButtonVariant.outline,
              mainAxisSize: MainAxisSize.min,
              onPress: busy || widget.rows.length >= 100 ? null : () => run(() => choose(links: false)),
              prefix: const Icon(FLucideIcons.plus),
              child: Text(translations.editor.attachFile),
            ),
            FButton(
              variant: FButtonVariant.outline,
              mainAxisSize: MainAxisSize.min,
              onPress: busy || widget.rows.length >= 100 ? null : () => run(() => choose(links: true)),
              prefix: const Icon(FLucideIcons.plus),
              child: Text(translations.common.addLink),
            ),
          ],
        ),
    ],
  );
}

/// How a document is described: a PRONOTE document, a file or a link.
String _documentKind(LessonFile row) => row.providerName != null
    ? translations.editor.pronoteDocument
    : row.fileId != null
    ? translations.editor.file
    : translations.editor.link;

/// Icon of a document: a link or a file.
IconData _documentIcon(LessonFile row) => row.url != null ? FLucideIcons.link2 : FLucideIcons.fileText;

/// Icon of the action that opens a document: a download or an external link.
IconData _openIcon(LessonFile row) => row.fileId != null ? FLucideIcons.download : FLucideIcons.externalLink;

/// A document of a lesson whose journal can only be read.
class _ReadOnlyDocument extends StatelessWidget with FTileMixin {
  /// Creates the tile of [row].
  const _ReadOnlyDocument({required this.row, required this.onOpen});

  /// Document or link.
  final LessonFile row;

  /// Opens the document, or null while it cannot be opened.
  final Future<void> Function()? onOpen;

  @override
  Widget build(BuildContext context) => FTile(
    onPress: onOpen,
    prefix: Icon(_documentIcon(row)),
    title: Text(row.label),
    subtitle: Text(_documentKind(row)),
    suffix: Icon(_openIcon(row)),
  );
}

/// A document of a lesson, with its name, its address and the actions that replace it.
class _EditableDocument extends StatelessWidget {
  /// Creates the editor of [row].
  const _EditableDocument({
    super.key,
    required this.row,
    required this.busy,
    required this.onOpen,
    required this.onRemove,
    required this.onUrlChanged,
    required this.onReplaceWithFile,
    required this.onReplaceWithLink,
  });

  /// Document or link, edited in place.
  final LessonFile row;

  /// Whether a file transfer is running.
  final bool busy;

  /// Opens the document, or null while it cannot be opened.
  final Future<void> Function()? onOpen;

  /// Removes the document from the lesson.
  final VoidCallback onRemove;

  /// Called after the address changed, so that the open action is updated.
  final VoidCallback onUrlChanged;

  /// Replaces the document by a file chosen by the user.
  final VoidCallback onReplaceWithFile;

  /// Replaces the document by an empty link.
  final VoidCallback onReplaceWithLink;

  @override
  Widget build(BuildContext context) {
    final String openLabel = row.providerName != null
        ? translations.editor.viewInPronote
        : row.fileId != null
        ? translations.editor.download
        : translations.editor.openLink;
    return Padding(
      padding: const EdgeInsets.only(bottom: LatteSpace.md),
      child: PaperPanel(
        padding: const EdgeInsets.all(LatteSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              children: [
                Icon(_documentIcon(row), size: 18, color: context.palette.roast),
                const SizedBox(width: LatteSpace.sm),
                Expanded(
                  child: Text(
                    _documentKind(row),
                    style: TextStyle(color: context.palette.muted, fontSize: LatteTextSize.sm),
                  ),
                ),
                IconAction(
                  icon: _openIcon(row),
                  label: openLabel,
                  onPress: onOpen,
                ),
                IconAction(
                  icon: FLucideIcons.x,
                  label: translations.editor.removeDocument,
                  onPress: busy ? null : onRemove,
                ),
              ],
            ),
            FTextField(
              control: FTextFieldControl.managed(
                initial: TextEditingValue(text: row.label),
                onChange: (v) => row.label = v.text,
              ),
              readOnly: row.libraryId != null,
              label: Text(translations.editor.documentName),
              maxLength: 500,
            ),
            if (row.containsKey('url'))
              FTextField(
                control: FTextFieldControl.managed(
                  initial: TextEditingValue(text: row.url ?? ''),
                  onChange: (v) {
                    row.url = v.text.trim();
                    onUrlChanged();
                  },
                ),
                readOnly: row.libraryId != null,
                label: Text(translations.editor.linkAddress),
                hint: 'https://…',
                keyboardType: TextInputType.url,
                autocorrect: false,
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FButton(
                  variant: FButtonVariant.outline,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  onPress: busy ? null : onReplaceWithFile,
                  prefix: const Icon(FLucideIcons.paperclip),
                  child: Text(translations.editor.replaceWithFile),
                ),
                if (row.url == null)
                  FButton(
                    variant: FButtonVariant.outline,
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    onPress: busy ? null : onReplaceWithLink,
                    prefix: const Icon(FLucideIcons.link2),
                    child: Text(translations.editor.replaceWithLink),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
