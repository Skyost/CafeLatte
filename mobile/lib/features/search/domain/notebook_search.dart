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

  /// Short extract from the most relevant line when the title alone does not match.
  final String? excerpt;
}

/// Keep the passage on one line of the source. A homework containing “page 59”
/// is more relevant than the first “page” in the lesson above it.
String? _excerpt(String body, List<String> words) {
  String best = '';
  int count = 0;
  int at = 0;
  for (final String line in body.split('\n')) {
    final String folded = fold(line);
    final List<int> positions = [
      for (final word in words)
        if (folded.indexOf(word) case final index when index >= 0) index,
    ];
    if (positions.length > count) {
      best = line;
      count = positions.length;
      at = positions.reduce((a, b) => a < b ? a : b);
      if (count == words.length) {
        break;
      }
    }
  }
  if (best.isEmpty) {
    return null;
  }
  // Folding can lengthen ligatures, so clamp the window to the original text.
  final int from = (at - 24).clamp(0, best.length);
  final int to = (from + 140).clamp(0, best.length);
  final String text = best.substring(from, to).replaceAll(RegExp(r'\s+'), ' ').trim();
  return '${from > 0 ? '…' : ''}$text${to < best.length ? '…' : ''}';
}

/// Include attached documents in the same passage as their lesson or homework.
Iterable<String> _documentNames(Map<dynamic, dynamic> data) sync* {
  for (final Map<dynamic, dynamic> file in (data['attachments'] as List? ?? []).whereType<Map<dynamic, dynamic>>()) {
    if (file['label'] case final String label) {
      yield label;
    }
  }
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
      ..._documentNames(data),
      for (final block in (data['additionalContents'] as List? ?? []).whereType<Map<dynamic, dynamic>>()) ..._documentNames(block),
      for (final assignment in courseAssignments(data)) ...[
        assignment.text,
        ..._documentNames(assignment),
      ],
      for (final todo in data['todos'] as List? ?? [])
        if (todo is Map) todo['text'],
      data['url'],
    ].whereType<String>().where((s) => s.isNotEmpty).join('\n');
    final String foldedHeading = fold(heading);
    final String all = '$foldedHeading\n${fold(body)}';
    if (!words.every(all.contains)) {
      continue;
    }
    final List<String> bodyWords = words.where((word) => !foldedHeading.contains(word)).toList();
    // Closer dates come first among equally relevant results.
    final DateTime? start = entry.start;
    final double distance = start == null ? 365.0 : (start.difference(reference).inHours.abs() / 24).clamp(0, 999).toDouble();
    scored.add((
      (bodyWords.isEmpty ? 0 : 1000) + distance,
      SearchResult(entry: entry, excerpt: bodyWords.isEmpty ? null : _excerpt(body, bodyWords)),
    ));
  }
  scored.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, result) in scored.take(limit)) result];
}
