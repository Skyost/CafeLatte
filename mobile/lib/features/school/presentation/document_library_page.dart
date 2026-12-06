import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/date_sheet.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/search/domain/notebook_search.dart' show fold;
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';

/// Selects an existing PRONOTE resource or returns an empty map for a new file or link.
class DocumentLibraryPage extends StatefulWidget {
  /// Creates the picker for the open lesson.
  const DocumentLibraryPage({super.key, required this.links, required this.load, required this.selected});

  /// Whether the teacher is adding links.
  final bool links;

  /// Reads the catalogue within the scope of the lesson's account.
  final Future<Json> Function() load;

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
        children: [
          FButton(
            variant: .outline,
            prefix: Icon(widget.links ? FLucideIcons.link : FLucideIcons.upload),
            onPress: () => Navigator.pop(context, <String, dynamic>{}),
            child: Text(widget.links ? translations.editor.libraryLink : translations.editor.libraryFiles),
          ),
          SectionLabel(text: translations.editor.libraryTitle),
          FTextField(
            hint: translations.common.search,
            control: FTextFieldControl.managed(onChange: (v) => setState(() => query = v.text)),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FButton(
              variant: .ghost,
              mainAxisSize: MainAxisSize.min,
              prefix: const Icon(FLucideIcons.slidersHorizontal),
              onPress: () => setState(() => filters = !filters),
              child: Text(translations.agenda.filters),
            ),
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
            const SizedBox(height: 8),
          ],
          if (result.connectionState == ConnectionState.waiting)
            const FProgress()
          else if (result.hasError) ...[
            Text(message(result.error!)),
            FButton(variant: .outline, onPress: () => setState(() => library = widget.load()), child: Text(translations.common.retry)),
          ] else if (found.isEmpty)
            FAlert(icon: const Icon(FLucideIcons.search), title: Text(translations.editor.libraryEmpty))
          else ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                translations.editor.libraryCount(shown: visible.length, total: found.length),
                style: TextStyle(color: context.palette.muted),
              ),
            ),
            FTileGroup(
              children: [
                for (final row in visible)
                  FTile(
                    prefix: Icon(widget.links ? FLucideIcons.link : FLucideIcons.fileText),
                    title: Text(row['attachment']['label'] as String),
                    subtitle: row['date'] == null && !widget.links
                        ? null
                        : Text([if (row['date'] case final String date) DateFormat.yMMMd('fr_FR').format(DateTime.parse(date)), if (widget.links) row['attachment']['url']].join(' · ')),
                    enabled: !isAttached(row['attachment'] as Json, result.requireData['attached'] as List),
                    onPress: () => Navigator.pop(context, Map<String, dynamic>.from(row['attachment'] as Json)),
                  ),
              ],
            ),
          ],
        ],
      );
    },
  );
}
