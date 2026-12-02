import 'package:intl/intl.dart';

/// Reads a homework deadline: DD/MM/YYYY from this editor and PRONOTE, or YYYY-MM-DD from the web editor.
///
/// Returns null for free text, such as a deadline imported from a calendar feed, and for impossible dates.
DateTime? parseDueDate(String? raw) {
  final String value = raw?.trim() ?? '';
  final RegExpMatch? french = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(value);
  final RegExpMatch? iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
  final List<int>? parts = french != null
      ? [french[3]!, french[2]!, french[1]!].map(int.parse).toList()
      : iso != null
      ? [iso[1]!, iso[2]!, iso[3]!].map(int.parse).toList()
      : null;
  if (parts == null) {
    return null;
  }
  final DateTime date = DateTime(parts[0], parts[1], parts[2]);
  return date.year == parts[0] && date.month == parts[1] && date.day == parts[2] ? date : null;
}

/// Displays a homework deadline, such as « jeudi 3 décembre », whichever editor stored it; free text is kept as is.
String dueLabel(String raw) {
  final DateTime? date = parseDueDate(raw);
  return date == null ? raw.trim() : DateFormat('EEEE d MMMM', 'fr_FR').format(date);
}
