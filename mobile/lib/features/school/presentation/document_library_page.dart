import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/date_sheet.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/search_result_message.dart';
import 'package:cafe_latte/design/widgets/service_panel.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/school/data/document_library.dart';
import 'package:cafe_latte/features/search/domain/notebook_search.dart' show fold;
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Selects an existing PRONOTE resource or returns an empty selection for a new file or link.
class DocumentLibraryPage extends StatefulWidget {
  /// Creates the picker for the open lesson.
  const DocumentLibraryPage({super.key, required this.links, required this.load, required this.selected});

  /// Whether the teacher is adding links.
  final bool links;

  /// Reads the catalogue within the scope of the lesson's account.
  final LibraryAccess load;

  /// Resources already attached to this content or assignment.
  final List<Json> selected;

  @override
  State<DocumentLibraryPage> createState() => _DocumentLibraryPageState();
}

class _DocumentLibraryPageState extends State<DocumentLibraryPage> {
  /// One request per visit, independent of changes to the filters.
  late Future<Json> library = widget.load();
  String query = '';
  DateTime? since;
  bool filters = false;
  bool sameClass = false;
  bool sameSubject = false;
  bool includeProgressions = true;
  int limit = 20;

  /// Multiple selection stays active while the teacher filters the catalogue.
  bool multiple = false;
  final Set<String> chosen = {};

  /// Requests the catalogue again with the current filters and selection.
  void reload() {
    setState(() {
      library = widget.load();
    });
  }

  /// Keep the one-tap path for a single file or collect several library IDs.
  void choose(Json file) {
    final String id = file['libraryId'] as String;
    if (!multiple) {
      Navigator.pop(context, [Map<String, dynamic>.from(file)]);
    } else {
      setState(() {
        if (!chosen.remove(id)) {
          chosen.add(id);
        }
      });
    }
  }

  /// Applies the lesson-relative filters to the catalogue, already sorted by recency.
  Iterable<Json> matches(Json data) {
    final String date = since == null ? '' : DateFormat('yyyy-MM-dd').format(since!);
    return (data['resources'] as List).cast<Json>().where((row) {
      final Json file = row['attachment'] as Json;
      return (file['url'] != null) == widget.links &&
          (!sameClass || row['sameClass'] == true) &&
          (!sameSubject || row['sameSubject'] == true) &&
          (includeProgressions || row['progression'] != true) &&
          ((row['date'] as String? ?? '').compareTo(date) >= 0) &&
          fold('${file['label']} ${file['url'] ?? ''}').contains(fold(query.trim()));
    });
  }

  /// Recognizes an existing attachment, including an unambiguous older import.
  bool isAttached(Json file, List<dynamic> original) => widget.selected.any((selected) {
    if (selected['libraryId'] != null) {
      return selected['libraryId'] == file['libraryId'];
    }
    if (selected['url'] != null) {
      return selected['url'] == file['url'];
    }
    if (selected['providerName'] == null) {
      return false;
    }
    final Iterable<Json> matches = original.cast<Json>().where((row) => row['providerName'] == selected['providerName']);
    return matches.length == 1 && matches.single['libraryId'] == file['libraryId'];
  });

  /// Keep an already-attached resource identifiable and its management action accessible.
  FTile resourceTile(Json row, List<dynamic> original) {
    final Json file = row['attachment'] as Json;
    final bool attached = isAttached(file, original);
    final bool selected = chosen.contains(file['libraryId']);
    final List<String> details = [
      if (row['date'] case final String date) DateFormat.yMMMd('fr_FR').format(DateTime.parse(date)),
      if (widget.links) file['url'] as String,
    ];
    return FTile(
      prefix: attached
          ? Icon(FLucideIcons.check, semanticLabel: translations.editor.libraryAttached)
          : multiple
          ? Semantics(checked: selected, child: Icon(selected ? FLucideIcons.squareCheck : FLucideIcons.square))
          : Icon(widget.links ? FLucideIcons.link : FLucideIcons.fileText),
      title: Text(file['label'] as String),
      subtitle: details.isEmpty ? null : Text(details.join(' · ')),
      suffix: row['manageable'] == true
          ? IconAction(
              icon: FLucideIcons.ellipsis,
              label: translations.editor.libraryManageNamed(name: file['label'] as String),
              onPress: () => manage(file),
            )
          : null,
      onPress: attached || (multiple && !selected && widget.selected.length + chosen.length >= 100) ? null : () => choose(file),
    );
  }

  /// Opens management separately so browsing filters survive renames and deletions.
  Future<void> manage(Json file) async {
    final Json? result = await Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) => _LibraryResourcePage(file: file, access: widget.load),
      ),
    );
    if (mounted && result != null) {
      setState(() {
        final Set<dynamic> available = (result['resources'] as List).map((r) => r['attachment']['libraryId']).toSet();
        chosen.retainAll(available);
        library = Future.value(result);
      });
    }
  }

  /// Pick the first day to include in the results.
  Future<void> chooseSince() async {
    final DateTime? selected = await pickDate(context, since ?? DateTime.now());
    if (mounted && selected != null) {
      setState(() => since = selected);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: library,
    builder: (context, result) {
      final List<Json> found = result.hasData ? matches(result.requireData).toList() : [];
      final Iterable<Json> visible = limit == 0 ? found : found.take(limit);
      return SubPage(
        title: widget.links ? translations.common.addLink : translations.editor.attachFile,
        footer: multiple
            ? Padding(
                padding: const EdgeInsets.fromLTRB(LatteSpace.lg, LatteSpace.sm, LatteSpace.lg, LatteSpace.md),
                child: FButton(
                  prefix: const Icon(FLucideIcons.paperclip),
                  onPress: chosen.isEmpty || !result.hasData
                      ? null
                      : () {
                          final List<Json> selected = [
                            for (final Json row in (result.requireData['resources'] as List).cast<Json>())
                              if (chosen.contains(row['attachment']['libraryId'])) Map<String, dynamic>.from(row['attachment'] as Json),
                          ];
                          Navigator.pop(context, selected);
                        },
                  child: Text(translations.editor.libraryJoin(count: chosen.length)),
                ),
              )
            : null,
        children: [
          FButton(
            variant: .outline,
            prefix: Icon(widget.links ? FLucideIcons.link : FLucideIcons.upload),
            onPress: () => Navigator.pop(context, <Json>[]),
            child: Flexible(child: Text(widget.links ? translations.editor.libraryLink : translations.editor.libraryFiles, textAlign: .center)),
          ),
          SectionLabel(text: translations.editor.libraryTitle),
          FTextField(
            hint: translations.common.search,
            control: FTextFieldControl.managed(onChange: (v) => setState(() => query = v.text)),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FButton(
                variant: .ghost,
                mainAxisSize: MainAxisSize.min,
                prefix: const Icon(FLucideIcons.slidersHorizontal),
                onPress: () => setState(() => filters = !filters),
                child: Text(translations.agenda.filters),
              ),
              if (result.hasData && (multiple || found.isNotEmpty))
                FButton(
                  variant: .ghost,
                  mainAxisSize: MainAxisSize.min,
                  prefix: const Icon(FLucideIcons.listChecks),
                  onPress: () => setState(() {
                    multiple = !multiple;
                    chosen.clear();
                  }),
                  child: Text(multiple ? translations.common.cancel : translations.editor.libraryMultiple),
                ),
            ],
          ),
          if (filters) ...[
            FCheckbox(label: Text(translations.editor.libraryClass), value: sameClass, onChange: (v) => setState(() => sameClass = v)),
            FCheckbox(label: Text(translations.editor.librarySubject), value: sameSubject, onChange: (v) => setState(() => sameSubject = v)),
            FCheckbox(label: Text(translations.editor.libraryProgressions), value: includeProgressions, onChange: (v) => setState(() => includeProgressions = v)),
            FButton(variant: .outline, onPress: chooseSince, child: Text([translations.editor.librarySince, if (since != null) DateFormat.yMd('fr_FR').format(since!)].join(' '))),
            if (since != null) FButton(variant: .ghost, onPress: () => setState(() => since = null), child: Text(translations.common.reset)),
            FSelect<int>(
              items: {
                for (final int count in [10, 20, 50]) translations.editor.libraryLast(count: count): count,
                translations.editor.libraryAll: 0,
              },
              control: FSelectControl.managed(initial: limit, onChange: (v) => setState(() => limit = v ?? 20)),
            ),
            const SizedBox(height: LatteSpace.sm),
          ],
          if (result.connectionState == ConnectionState.waiting)
            const FProgress()
          else if (result.hasError)
            ServicePanel(
              title: translations.editor.libraryUnavailable,
              icon: FLucideIcons.library,
              message: message(result.error!),
              actions: [(label: translations.common.retry, onPress: reload)],
            )
          else if (found.isEmpty)
            SearchResultMessage(translations.editor.libraryEmpty)
          else ...[
            Padding(
              padding: const EdgeInsets.only(bottom: LatteSpace.sm),
              child: Text(
                translations.editor.libraryCount(shown: visible.length, total: found.length),
                style: TextStyle(color: context.palette.muted),
              ),
            ),
            FTileGroup(
              children: [
                for (final row in visible) resourceTile(row, result.requireData['attached'] as List),
              ],
            ),
          ],
        ],
      );
    },
  );
}

/// Management of one resource, leaving the lesson editor and its filters intact.
class _LibraryResourcePage extends StatefulWidget {
  const _LibraryResourcePage({required this.file, required this.access});
  final Json file;
  final LibraryAccess access;
  @override
  State<_LibraryResourcePage> createState() => _LibraryResourcePageState();
}

class _LibraryResourcePageState extends State<_LibraryResourcePage> {
  late final String original = widget.file['label'] as String;
  late final int dot = original.lastIndexOf('.');
  late final String extension = widget.file['providerName'] != null && dot > 0 && dot < original.length - 1 ? original.substring(dot) : '';
  late String name = original.substring(0, original.length - extension.length);
  bool busy = false;
  String? error;

  /// Confirms global deletion and forwards a provider-specific warning only after acceptance.
  Future<void> apply({required bool delete}) async {
    if (busy) {
      return;
    }
    if (delete &&
        !await confirmAction(
          context,
          title: translations.editor.libraryDeleteTitle,
          text: translations.editor.libraryDeleteImpact(name: original),
          confirm: translations.editor.libraryDelete,
        )) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final LibraryEdit edit = LibraryEdit(widget.file, name: delete ? null : name.trim() + extension);
      Json result = await widget.access(edit);
      if (result['confirmation'] case final String warning) {
        if (!mounted || !await confirmAction(context, title: translations.editor.libraryConfirm, text: warning, confirm: translations.editor.libraryConfirmDelete)) {
          return;
        }
        result = await widget.access(LibraryEdit(widget.file, confirmation: warning));
        if (result['confirmation'] != null) {
          throw FormatException(translations.editor.libraryWarningChanged);
        }
      }
      if (mounted) {
        Navigator.pop(context, result);
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = message(e));
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: SubPage(
      title: translations.editor.libraryManage,
      children: [
        CardTitle(text: original, icon: widget.file['url'] == null ? FLucideIcons.fileText : FLucideIcons.link),
        const SizedBox(height: LatteSpace.sm),
        Text(translations.editor.libraryRenameImpact, style: TextStyle(color: context.palette.muted)),
        const SizedBox(height: LatteSpace.xl),
        FTextField(
          label: Text(translations.editor.libraryName),
          enabled: !busy,
          maxLength: 500 - extension.length,
          control: FTextFieldControl.managed(
            initial: TextEditingValue(text: original.substring(0, original.length - extension.length)),
            onChange: (v) => setState(() => name = v.text),
          ),
          suffixBuilder: extension.isEmpty
              ? null
              : (_, _, _) => Padding(
                  padding: const EdgeInsets.only(right: LatteSpace.md),
                  child: Text(extension),
                ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: LatteSpace.md),
            child: NotebookAlert(error!, icon: FLucideIcons.info),
          ),
        const SizedBox(height: LatteSpace.lg),
        FButton(
          prefix: const Icon(FLucideIcons.pencil),
          onPress: busy || name.trim().isEmpty || name.trim() + extension == original ? null : () => apply(delete: false),
          child: Text(translations.editor.libraryRename),
        ),
        const SizedBox(height: LatteSpace.md),
        FButton(
          variant: .ghost,
          prefix: Icon(FLucideIcons.trash2, color: context.palette.danger),
          onPress: busy ? null : () => apply(delete: true),
          child: Text(translations.editor.libraryRemove, style: TextStyle(color: context.palette.danger)),
        ),
      ],
    ),
  );
}
