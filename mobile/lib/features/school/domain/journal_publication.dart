import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';

/// Sections of a lesson journal, published one after the other.
const List<String> journalFields = ['content', 'homework'];

/// Steps reported while a lesson is being published.
enum PublicationStep {
  /// The journal is read from PRONOTE.
  read,

  /// A prepared content type is changed in PRONOTE.
  type,

  /// The content of the lesson is sent.
  content,

  /// The homework is sent.
  homework,
}

/// What a publication changed in PRONOTE, with the journal as read at the end.
class PublicationOutcome {
  /// Creates the outcome of a publication.
  const PublicationOutcome({
    required this.reply,
    required this.published,
    required this.types,
    required this.unknownTypes,
    this.declined = false,
    this.writeError,
  });

  /// Last reply of the server, describing each section.
  final Json reply;

  /// Sections sent and confirmed by PRONOTE.
  final List<String> published;

  /// Content types changed in PRONOTE.
  final List<String> types;

  /// Prepared types that the school does not offer.
  final List<String> unknownTypes;

  /// Error from a later write after another section was confirmed.
  final Object? writeError;

  /// Whether the teacher declined to publish the other drafts of the journal.
  final bool declined;

  /// State of [field] as compared by the server, or null when the field is not available.
  String? stateOf(String field) => (reply['fields'] as Map?)?[field]?['state'] as String?;
}

/// Publishes a saved lesson in one go: reads PRONOTE, applies the prepared content types, then sends each section ready to be sent.
///
/// Every write carries the version just read, so the server rejects it if PRONOTE changed in the meantime.
Future<PublicationOutcome> publishLesson({
  required Future<Json> Function(Json body) request,
  required String itemId,
  required Map<dynamic, dynamic> drafts,
  required Future<bool> Function() confirmWhole,
  bool requireAutomaticVisibility = false,
  void Function(PublicationStep step)? progress,
}) async {
  Future<Json> read() {
    progress?.call(PublicationStep.read);
    return request({'action': 'read', 'itemId': itemId, 'nativeOnly': true});
  }

  Json reply = await read();
  // Older instances treat a missing date as permission to publish immediately.
  // Stop before any write, including a change of content type.
  if (requireAutomaticVisibility &&
      reply['provider'] == 'device' &&
      reply['automaticPublication'] is! bool &&
      (reply['fields'] as Map?)?.values.whereType<Map<dynamic, dynamic>>().any((field) => field['state'] == 'write') == true) {
    throw StateError(translations.school.updateVisibility);
  }
  final List<String> types = [];
  final List<String> unknownTypes = [];
  final Set<String> tried = {};
  String? draftFor(List<Map<dynamic, dynamic>> blocks, Map<dynamic, dynamic> block) {
    final Map<dynamic, dynamic> pending = reply['categoryDrafts'] as Map<dynamic, dynamic>? ?? drafts;
    final Object? draft = pending[block['key']] ?? (blocks.length == 1 ? pending['single'] : null);
    return draft is String && draft.isNotEmpty ? draft : null;
  }

  // Each type change stores the lesson again, so the journal is read anew before the next one.
  while (reply['provider'] == 'device' && !journalIsReadOnly(reply['journalAccess'])) {
    final List<Map<dynamic, dynamic>> blocks = (reply['categories'] as List<dynamic>? ?? []).whereType<Map<dynamic, dynamic>>().toList();
    final int index = blocks.indexWhere((block) {
      final String? draft = draftFor(blocks, block);
      final int position = blocks.indexOf(block);
      return draft != null && draft != block['name'] && !tried.contains('$position:$draft') && blocks.where((b) => b['key'] == block['key']).length == 1;
    });
    if (index < 0) {
      break;
    }
    final String value = draftFor(blocks, blocks[index])!;
    tried.add('$index:$value');
    progress?.call(PublicationStep.type);
    final Json choices = await request({
      'action': 'categoryChoices',
      'itemId': itemId,
      'key': reply['key'],
      'blocks': blocks,
      'index': index,
    });
    // Loading the school's types may store the lesson, which renews the version to send.
    reply = {...reply, 'key': choices['key'] ?? reply['key']};
    if (!(choices['options'] as List<dynamic>? ?? []).contains(value)) {
      unknownTypes.add(value);
      continue;
    }
    final Json set = await request({
      'action': 'categorySet',
      'itemId': itemId,
      'key': reply['key'],
      'blocks': blocks,
      'index': index,
      'value': value,
    });
    if (set['confirmed'] != true) {
      throw StateError(translations.school.categoryNotConfirmed);
    }
    types.add(value);
    reply = await read();
  }
  Map<dynamic, dynamic>? fieldOf(String field) => (reply['fields'] as Map?)?[field] as Map?;
  final bool whole = journalFields.any((field) => fieldOf(field)?['state'] == 'write' && fieldOf(field)?['whole'] == true);
  final List<String> published = [];
  if (whole && !await confirmWhole()) {
    return PublicationOutcome(reply: reply, published: published, types: types, unknownTypes: unknownTypes, declined: true);
  }
  for (final String field in journalFields) {
    final Map<dynamic, dynamic>? status = fieldOf(field);
    if (status?['state'] != 'write') {
      continue;
    }
    progress?.call(field == 'content' ? PublicationStep.content : PublicationStep.homework);
    try {
      final Json after = await request({
        'action': 'write',
        'itemId': itemId,
        'field': field,
        'publishWholeJournal': whole && status?['whole'] == true,
        'key': reply['key'],
        'value': status?['value'],
        'expected': (reply['remote'] as Map?)?[field],
      });
      if (after['published'] != true) {
        throw StateError(translations.school.publicationNotConfirmed);
      }
      reply = after;
    } catch (error) {
      if (published.isEmpty) {
        rethrow;
      }
      return PublicationOutcome(reply: reply, published: published, types: types, unknownTypes: unknownTypes, writeError: error);
    }
    published.add(field);
  }
  return PublicationOutcome(reply: reply, published: published, types: types, unknownTypes: unknownTypes);
}
