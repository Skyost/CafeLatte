import 'dart:convert';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/editor/domain/due_date.dart';
import 'package:cafe_latte/i18n/strings.g.dart';

/// How an agenda action transfers a lesson journal.
enum LessonClipboardAction {
  /// Copies the contents of the selected lesson.
  copy,

  /// Adds the copied blocks and homework to the destination.
  append,

  /// Replaces the destination journal while retaining its schedule.
  replace(replaces: true),

  /// Adds the copy and publishes the resulting lesson.
  appendAndSend(sends: true),

  /// Replaces the contents and homework and publishes the resulting lesson.
  replaceAndSend(replaces: true, sends: true);

  /// Keeps the paste policy independent from the decision to send.
  const LessonClipboardAction({this.replaces = false, this.sends = false});

  /// Whether to discard the destination contents and homework before pasting.
  final bool replaces;

  /// Whether to save and publish after a successful paste.
  final bool sends;
}

/// A snapshot of the editable contents of an event, held only in the open notebook.
class EventContent {
  const EventContent._(this.source, this.blocks, this.assignments, this.notes, this.omitted, this.mixedTypes, this.schoolId);

  /// Creates an independent copy and removes identities belonging to the source lesson.
  factory EventContent.snapshot({required String source, required List<Json> blocks, required List<Json> assignments, bool mixedTypes = false, String? schoolId, List<Json> attached = const []}) {
    bool omitted = false;
    List<Json> files(Json row) {
      final List<Json> result = [];
      for (final Json file in (row['attachments'] as List<dynamic>? ?? []).cast<Json>()) {
        if (file['providerName'] != null) {
          final List<Json> matches = attached.where((f) => f['providerName'] == file['providerName']).toList();
          if (schoolId != null && file['libraryId'] is String) {
            result.add(Map.of(file));
          } else if (schoolId != null && matches.length == 1) {
            result.add(Map.of(matches.single));
          } else {
            omitted = true;
          }
          continue;
        }
        final String label = file['label'] as String? ?? '';
        final String? id = file['fileId'] as String?;
        final String? url = file['url'] as String?;
        final Uri? uri = url == null ? null : Uri.tryParse(url);
        final bool validFile = id != null && url == null && RegExp(r'^[a-f0-9]{64}$').hasMatch(id);
        final bool validLink = id == null && uri != null && url!.length <= 4096 && {'http', 'https'}.contains(uri.scheme) && uri.host.isNotEmpty && uri.userInfo.isEmpty;
        if (label.trim().isNotEmpty && label.length <= 500 && (validFile || validLink)) {
          result.add(Map.of(file));
        }
      }
      return result;
    }

    final List<Json> copiedBlocks = [];
    final List<Json> copiedWork = [];
    final List<String> paragraphs = [];
    Iterable<String> labels(List<Json> rows) => rows.map((row) => row['url'] == null ? row['label'] as String : "${row['label']} — ${row['url']}");
    for (final block in blocks) {
      final String title = block['title'] as String;
      final List<dynamic> ops = block['ops'] as List<dynamic>;
      final String body = ops.map((op) => op['insert'] as String).join().replaceFirst(RegExp(r'\n$'), '');
      final List<Json> attachments = files(block);
      final String? type = block['plannedCategory'] as String?;
      if ((type == null || type.isEmpty) && title.trim().isEmpty && body.trim().isEmpty && attachments.isEmpty) {
        continue;
      }
      copiedBlocks.add({
        'title': title,
        'plannedCategory': ?type,
        'ops': jsonDecode(jsonEncode(ops)),
        'attachments': attachments,
      });
      final String text = [title, body, ...labels(attachments)].where((line) => line.trim().isNotEmpty).join('\n');
      paragraphs.add(text.isEmpty ? type ?? '' : text);
    }
    final List<String> work = [];
    for (final row in assignments) {
      final String text = row['text'] as String? ?? '';
      final List<Json> attachments = files(row);
      if (text.trim().isEmpty && attachments.isEmpty) {
        continue;
      }
      final String? due = row['due'] as String?;
      copiedWork.add({'text': text, 'due': ?due, 'attachments': attachments});
      final String instructions = [if (text.isNotEmpty) text, if (due != null && due.isNotEmpty) dueLabel(due)].join(' · ');
      work.add([if (instructions.isNotEmpty) instructions, ...labels(attachments)].join('\n'));
    }
    if (work.isNotEmpty) {
      paragraphs.add([translations.common.homework, ...work].join('\n'));
    }
    return EventContent._(source, copiedBlocks, copiedWork, paragraphs.join('\n\n'), omitted, mixedTypes, schoolId);
  }

  /// Human-readable name shown on the paste action.
  final String source;

  /// Ordered rich-text sections and portable attachments.
  final List<Json> blocks;

  /// Homework instructions, due dates and portable attachments.
  final List<Json> assignments;

  /// Plain-text representation for notes and the operating system clipboard.
  final String notes;

  /// Whether the source contained documents bound to its PRONOTE session.
  final bool omitted;

  /// A legacy combined text had several distinct types with no individual content boundaries.
  final bool mixedTypes;

  /// Linked school that owns any provider document references in this copy.
  final String? schoolId;

  /// Whether this copy contains a file which cannot travel to another school.
  bool get schoolFiles => [...blocks, ...assignments].any((row) => (row['attachments'] as List<Json>).any((file) => file['providerName'] != null));
}
