import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/search_result_message.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/bookmarks/presentation/bookmark_list.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/search/domain/notebook_search.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';

const Map<String, IconData> _icons = {
  'lesson': FLucideIcons.calendarDays,
  'course': FLucideIcons.bookOpen,
  'meeting': FLucideIcons.users,
  'council': FLucideIcons.users,
  'task': FLucideIcons.squareCheck,
  'note': FLucideIcons.stickyNote,
  'board': FLucideIcons.monitor,
  'link': FLucideIcons.link2,
};

/// Search every entry of the open notebook. Returns the chosen entry to the caller.
class SearchPage extends ConsumerStatefulWidget {
  /// Creates the search page.
  const SearchPage({super.key});
  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final query = TextEditingController();

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  String detail(Entry entry) {
    if (entry.kind == 'course') {
      return translations.courses.editCourse;
    }
    if (entry.kind == 'link') {
      return entry.data['url'] as String? ?? '';
    }
    final DateTime? start = entry.start;
    return [
          if (start != null)
            DateFormat(
              entry.kind == 'task' ? 'EEE d MMM' : 'EEE d MMM, HH:mm',
              'fr_FR',
            ).format(start),
          entry.data['group'],
          entry.data['location'],
        ]
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join(', ')
        .ifEmpty(
          kinds[entry.kind] ?? '',
        );
  }

  @override
  Widget build(BuildContext context) {
    final List<Entry> entries = ref.watch(workspaceProvider).entries;
    return ValueListenableBuilder(
      valueListenable: query,
      builder: (context, value, _) {
        final String text = value.text.trim();
        final List<SearchResult> results = searchNotebook(entries, text);
        return SubPage(
          title: translations.common.search,
          children: [
            FTextField(
              control: FTextFieldControl.managed(controller: query),
              autofocus: true,
              hint: translations.search.placeholder,
              prefixBuilder: (context, style, variants) => Padding(
                padding: const EdgeInsetsDirectional.only(start: LatteSpace.md),
                child: Icon(FLucideIcons.search, size: 18, color: context.palette.muted),
              ),
              textInputAction: TextInputAction.search,
            ),
            const SizedBox(height: LatteSpace.lg),
            if (results.isNotEmpty)
              FTileGroup(
                children: [
                  for (final result in results)
                    FTile(
                      onPress: result.entry.kind == 'link' ? () => openBookmark(context, result.entry) : () => Navigator.pop(context, result.entry),
                      prefix: Icon(
                        _icons[result.entry.kind] ?? FLucideIcons.fileText,
                      ),
                      title: Text(
                        [
                          result.entry.timetableTitle,
                          if (result.entry.data['lessonTitle'] case final String heading when heading != result.entry.title && heading != result.entry.timetableTitle) heading,
                        ].whereType<String>().where((s) => s.isNotEmpty).join(', '),
                      ),
                      subtitle: Text(
                        result.excerpt == null ? detail(result.entry) : '${detail(result.entry)}\n${result.excerpt}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      suffix: Icon(result.entry.kind == 'link' ? FLucideIcons.externalLink : FLucideIcons.chevronRight),
                    ),
                ],
              )
            else if (text.isNotEmpty)
              SearchResultMessage(translations.search.noResult(text: text))
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: LatteSpace.xs),
                child: Text(
                  translations.search.hint,
                  style: TextStyle(color: context.palette.muted),
                ),
              ),
          ],
        );
      },
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
