import 'dart:convert';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:crypto/crypto.dart';

/// The teacher portal distinguishes schools, including when two schools share a lesson title.
String visibilitySchool(Json data) => [data['schoolPortal'], data['schoolId'], data['visibilitySchool']].whereType<String>().where((s) => s.isNotEmpty).firstOrNull ?? '';

/// Canonical key shared with the web notebook, independent of group, date and room.
String lessonTypeKey(Json data) => jsonEncode([visibilitySchool(data), (data['title'] as String).trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ')]);

/// Reproduces the notebook's source UUID so concurrent clients address the same rule.
String visibilityRuleId(Json lesson) => notebookSourceId('lesson-visibility:${lessonTypeKey(lesson)}');

/// Deterministic identity for imports and class mappings, shared with the web client.
String notebookSourceId(String key) {
  final List<int> bytes = sha256.convert(utf8.encode('cafe-latte:ical:$key')).bytes.take(16).toList();
  bytes[6] = bytes[6] & 15 | 128;
  bytes[8] = bytes[8] & 63 | 128;
  final String hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Apply the notebook's active rules to all current occurrences, including newly imported ones.
List<Entry> applyLessonVisibility(List<Entry> entries) {
  final Set<String> rules = {
    for (final entry in entries)
      if (!entry.deleted && entry.kind == 'lessonVisibility') lessonTypeKey(entry.data),
  };
  if (rules.isEmpty) {
    return entries;
  }
  return [
    for (final entry in entries)
      if (entry.kind == 'lesson' && rules.contains(lessonTypeKey(entry.data))) entry.withVisibilityRule() else entry,
  ];
}
