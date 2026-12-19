import 'dart:convert';

import 'package:cafe_latte/core/network/api_exception.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/progress_dialog.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_color_sheet.dart';
import 'package:cafe_latte/features/editor/presentation/lesson_format_bar.dart';
import 'package:cafe_latte/features/editor/presentation/renew_connection_notice.dart';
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
class LessonBodyEditor extends StatefulWidget {
  /// Creates the editor for [controller].
  const LessonBodyEditor({super.key, required this.controller});

  /// Content being edited.
  final q.QuillController controller;

  @override
  State<LessonBodyEditor> createState() => _LessonBodyEditorState();
}

/// Keep the same input connection as the keyboard resizes the enclosing form.
class _LessonBodyEditorState extends State<LessonBodyEditor> {
  /// One focus node per document, independent of the task and title fields.
  final FocusNode _focus = FocusNode();

  /// Quill needs a stable controller even when the form owns the scrolling.
  final ScrollController _scroll = ScrollController();

  /// Locates the insertion point in a document taller than the viewport.
  final GlobalKey<q.EditorState> _editor = GlobalKey<q.EditorState>();

  /// Coalesces selection and keyboard changes within a frame.
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_revealCaret);
    widget.controller.addListener(_revealCaret);
  }

  @override
  void didUpdateWidget(LessonBodyEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_revealCaret);
      widget.controller.addListener(_revealCaret);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.viewInsetsOf(context);
    _revealCaret();
  }

  /// Reveal only the active line after the footer has moved above the keyboard.
  void _revealCaret() {
    if (_scheduled || !_focus.hasFocus) {
      return;
    }
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || !_focus.hasFocus) {
        return;
      }
      final q.RenderEditor? editor = _editor.currentState?.renderEditor;
      final TextSelection selection = widget.controller.selection;
      if (editor != null && editor.attached && selection.isValid && selection.isCollapsed) {
        editor.showOnScreen(rect: editor.getLocalRectForCaret(selection.extent).inflate(LatteSpace.md));
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_revealCaret);
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q.QuillController controller = widget.controller;
    final LattePalette palette = context.palette;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.page,
        border: Border.all(color: palette.controlBorder),
        borderRadius: BorderRadius.circular(LatteRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!controller.readOnly) LessonFormatBar(controller: controller),
          Material(
            type: MaterialType.transparency,
            child: q.QuillEditor(
              focusNode: _focus,
              scrollController: _scroll,
              controller: controller,
              config: q.QuillEditorConfig(
                editorKey: _editor,
                padding: const EdgeInsets.all(LatteSpace.md),
                minHeight: 120,
                scrollable: false,
                enableInteractiveSelection: true,
                placeholder: translations.editor.lessonPlaceholder,
                customStyleBuilder: (attribute) => lessonPaintStyle(palette, attribute),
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

  /// Field label when these documents belong to a homework assignment.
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
  Widget build(BuildContext context) => FLabel(
    layout: .vertical,
    label: Text(widget.heading ?? translations.editor.documents),
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        if (reconnectPortal case final String school) ...[
          RenewConnectionNotice(
            translations.editor.pronoteReconnectDocument,
            onRenew: busy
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
            spacing: LatteSpace.sm,
            runSpacing: LatteSpace.sm,
            children: [
              FButton(
                variant: FButtonVariant.outline,
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                onPress: busy || widget.rows.length >= 100 ? null : () => run(() => choose(links: false)),
                prefix: const Icon(FLucideIcons.paperclip),
                child: Flexible(
                  child: Text(translations.editor.file, semanticsLabel: translations.editor.attachFile, textAlign: TextAlign.center),
                ),
              ),
              FButton(
                variant: FButtonVariant.outline,
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                onPress: busy || widget.rows.length >= 100 ? null : () => run(() => choose(links: true)),
                prefix: const Icon(FLucideIcons.link2),
                child: Flexible(
                  child: Text(translations.editor.link, semanticsLabel: translations.common.addLink, textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
      ],
    ),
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
class _EditableDocument extends StatefulWidget {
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
  State<_EditableDocument> createState() => _EditableDocumentState();
}

class _EditableDocumentState extends State<_EditableDocument> {
  /// New links need their fields immediately. Existing documents start as a single row.
  late bool expanded = widget.row.label.isEmpty || widget.row.url == '';

  @override
  Widget build(BuildContext context) {
    final LessonFile row = widget.row;
    final bool busy = widget.busy;
    final String openLabel = row.providerName != null
        ? translations.editor.viewInPronote
        : row.fileId != null
        ? translations.editor.download
        : translations.editor.openLink;
    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.only(bottom: LatteSpace.sm),
        child: FTileGroup(
          children: [
            FTile(
              onPress: widget.onOpen,
              prefix: Icon(_documentIcon(row)),
              title: Text(row.label, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(_documentKind(row)),
              suffix: IconAction(
                icon: FLucideIcons.pencil,
                label: translations.editor.editDocument(name: row.label),
                onPress: busy ? null : () => setState(() => expanded = true),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: LatteSpace.md),
      child: PaperPanel(
        padding: const EdgeInsets.all(LatteSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: LatteSpace.sm,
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
                if (row.label.isNotEmpty && row.url != '')
                  IconAction(
                    icon: FLucideIcons.chevronUp,
                    label: translations.editor.closeDocument(name: row.label),
                    onPress: () => setState(() => expanded = false),
                  ),
                IconAction(
                  icon: _openIcon(row),
                  label: openLabel,
                  onPress: widget.onOpen,
                ),
                IconAction(
                  icon: FLucideIcons.x,
                  label: translations.editor.removeDocument,
                  onPress: busy ? null : widget.onRemove,
                ),
              ],
            ),
            FTextField(
              control: FTextFieldControl.managed(
                initial: TextEditingValue(text: row.label),
                onChange: (v) => setState(() => row.label = v.text),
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
                    widget.onUrlChanged();
                  },
                ),
                readOnly: row.libraryId != null,
                label: Text(translations.editor.linkAddress),
                hint: 'https://…',
                keyboardType: TextInputType.url,
                autocorrect: false,
              ),
            Wrap(
              spacing: LatteSpace.sm,
              runSpacing: LatteSpace.sm,
              children: [
                FButton(
                  variant: FButtonVariant.outline,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  onPress: busy ? null : widget.onReplaceWithFile,
                  prefix: const Icon(FLucideIcons.paperclip),
                  child: Flexible(child: Text(translations.editor.replaceWithFile, textAlign: TextAlign.center)),
                ),
                if (row.url == null)
                  FButton(
                    variant: FButtonVariant.outline,
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    onPress: busy ? null : widget.onReplaceWithLink,
                    prefix: const Icon(FLucideIcons.link2),
                    child: Flexible(child: Text(translations.editor.replaceWithLink, textAlign: TextAlign.center)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
