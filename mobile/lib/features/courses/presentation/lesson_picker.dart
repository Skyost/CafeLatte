import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/search_result_message.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/search/domain/notebook_search.dart' show fold;
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';

/// Searches and sorts agenda lessons, to import one or to link them to a reusable plan.
class LessonPicker extends StatefulWidget {
  /// Offers [lessons], each drawn by [tile].
  const LessonPicker({super.key, required this.lessons, required this.tile, required this.empty, this.first});

  /// Lessons with a date, in any order.
  final Iterable<Entry> lessons;

  /// Draws one lesson with its date and class.
  final FTileMixin Function(Entry lesson, String details) tile;

  /// Explains why the list is empty before any search.
  final String empty;

  /// Keeps some lessons above the others, whatever the chosen order.
  final bool Function(Entry lesson)? first;

  @override
  State<LessonPicker> createState() => _LessonPickerState();
}

class _LessonPickerState extends State<LessonPicker> {
  /// Lessons drawn before asking for more.
  static const int _page = 30;

  String query = '';
  bool newestFirst = true;
  int limit = _page;

  /// Date, time and class, as shown under the title and matched by the search.
  String details(Entry lesson) => [DateFormat('EEE d MMM yyyy, HH:mm', 'fr_FR').format(lesson.start!), lesson.data['group']].whereType<String>().where((text) => text.isNotEmpty).join(' · ');

  @override
  Widget build(BuildContext context) {
    final String match = fold(query);
    final List<Entry> matches =
        widget.lessons.where((e) => fold([e.title, e.data['lessonTitle'], details(e), DateFormat('dd/MM/yyyy yyyy-MM-dd d MMMM').format(e.start!)].join(' ')).contains(match)).toList()..sort((a, b) {
          final bool left = widget.first?.call(a) ?? false;
          final bool right = widget.first?.call(b) ?? false;
          return left == right
              ? compareSchedule(a, b, newestFirst: newestFirst)
              : left
              ? -1
              : 1;
        });
    if (widget.lessons.isEmpty) {
      return SearchResultMessage(widget.empty);
    }
    return Column(
      crossAxisAlignment: .stretch,
      spacing: LatteSpace.lg,
      children: [
        FTextField(
          label: Text(translations.courses.searchLessons),
          prefixBuilder: (context, style, variants) => Padding(
            padding: const EdgeInsetsDirectional.only(start: LatteSpace.md),
            child: Icon(FLucideIcons.search, size: 18, color: context.palette.muted),
          ),
          control: FTextFieldControl.managed(
            onChange: (value) => setState(() {
              query = value.text.trim();
              limit = _page;
            }),
          ),
        ),
        Segmented<bool>(
          label: translations.courses.order,
          expand: true,
          minimumChoiceWidth: 130,
          values: {true: translations.courses.newestFirst, false: translations.courses.oldestFirst},
          value: newestFirst,
          onChanged: (value) => setState(() {
            newestFirst = value;
            limit = _page;
          }),
        ),
        if (matches.isEmpty) SearchResultMessage(translations.courses.emptyLessons) else FTileGroup(children: [for (final row in matches.take(limit)) widget.tile(row, details(row))]),
        if (matches.length > limit)
          FButton(
            variant: FButtonVariant.outline,
            onPress: () => setState(() => limit += _page),
            child: Flexible(child: Text(translations.courses.more, textAlign: .center)),
          ),
      ],
    );
  }
}
