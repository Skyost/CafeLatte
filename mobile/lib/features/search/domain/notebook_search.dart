import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:clock/clock.dart';

const _plain = {
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'á': 'a',
  'ã': 'a',
  'å': 'a',
  'ç': 'c',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'î': 'i',
  'ï': 'i',
  'í': 'i',
  'ì': 'i',
  'ô': 'o',
  'ö': 'o',
  'ó': 'o',
  'ò': 'o',
  'õ': 'o',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ú': 'u',
  'ÿ': 'y',
  'ñ': 'n',
  'œ': 'oe',
  'æ': 'ae',
  'ᵉ': 'e',
  'ʳ': 'r',
  'ᵈ': 'd',
  'ˢ': 's',
  'ᵗ': 't',
  'ⁿ': 'n',
  '’': "'",
};

/// Compare words without case, accents or superscripts, so “5e” finds “5ᵉ”.
String fold(String text) {
  final String lower = text.toLowerCase();
  final out = StringBuffer();
  for (final int rune in lower.runes) {
    final String char = String.fromCharCode(rune);
    out.write(_plain[char] ?? char);
  }
  return out.toString();
}

/// A notebook entry matching every word of the query, with the passage to display.
class SearchResult {
  /// Creates a result for [entry].
  const SearchResult({required this.entry, required this.excerpt});

  /// Matching entry.
  final Entry entry;

  /// Short extract around the first match in the body, when the title alone does not match.
  final String? excerpt;
}

String? _excerpt(String body, List<String> words) {
  final String folded = fold(body);
  final List<int> positions = [
    for (final word in words)
      if (folded.indexOf(word) case final at when at >= 0) at,
  ];
  if (positions.isEmpty) {
    return null;
  }
  // Folding can lengthen ligatures, so clamp the window to the original text.
  final int at = positions.reduce((a, b) => a < b ? a : b).clamp(0, body.length);
  final int from = (at - 40).clamp(0, body.length);
  final int to = (from + 140).clamp(0, body.length);
  final String text = body.substring(from, to).replaceAll(RegExp(r'\s+'), ' ').trim();
  return '${from > 0 ? '…' : ''}$text${to < body.length ? '…' : ''}';
}

/// Search titles first, then classes, rooms, lesson content, homework, checklists and links.
List<SearchResult> searchNotebook(
  Iterable<Entry> entries,
  String query, {
  DateTime? now,
  int limit = 40,
}) {
  final List<String> words = fold(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) {
    return [];
  }
  final DateTime reference = now ?? clock.now();
  final scored = <(double, SearchResult)>[];
  for (final entry in entries) {
    if (entry.deleted || const {'lessonVisibility', 'courseClass', 'courseChapter', 'courseLevel'}.contains(entry.kind) || entry.data['sourceCalendarKind'] == 'excluded') {
      continue;
    }
    final Json data = entry.data;
    final String heading = [
      data['title'],
      data['lessonTitle'],
      data['group'],
      data['location'],
    ].whereType<String>().where((s) => s.isNotEmpty).join(' ');
    final String body = [
      if (entry.kind == 'lesson' || entry.kind == 'course') lessonBody(data) else data['content'],
      data['homework'],
      for (final todo in data['todos'] as List? ?? [])
        if (todo is Map) todo['text'],
      data['url'],
    ].whereType<String>().where((s) => s.isNotEmpty).join('\n');
    final String foldedHeading = fold(heading);
    final String all = '$foldedHeading\n${fold(body)}';
    if (!words.every(all.contains)) {
      continue;
    }
    final bool inHeading = words.every(foldedHeading.contains);
    // Closer dates come first among equally relevant results.
    final DateTime? start = entry.start;
    final double distance = start == null ? 365.0 : (start.difference(reference).inHours.abs() / 24).clamp(0, 999).toDouble();
    scored.add((
      (inHeading ? 0 : 1000) + distance,
      SearchResult(entry: entry, excerpt: inHeading ? null : _excerpt(body, words)),
    ));
  }
  scored.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, result) in scored.take(limit)) result];
}
