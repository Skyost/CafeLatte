import 'package:cafe_latte/core/utils/json.dart';
import 'package:collection/collection.dart';

/// Reconciles an open lesson with a newer observation without separating related journal fields.
({Json data, bool conflict, bool locked}) mergeLessonDraft({
  required Json original,
  required Json initialForm,
  required Json edited,
  required Json latest,
}) {
  const equality = DeepCollectionEquality();
  const content = ['content', 'contentOps', 'contentId', 'plannedCategory', 'lessonTitle', 'additionalContents', 'categoryDrafts', 'attachments'];
  const visibility = ['publicationDate', 'publicationMode'];
  const homework = ['assignments', 'homework'];
  final Json result = {...latest};
  bool conflict = false;
  bool locked = false;
  for (final fields in [
    content,
    homework,
    visibility,
    ['todos'],
    ['courseId'],
    ['hidden'],
    ['reminderMinutes'],
  ]) {
    if (fields.every((field) => equality.equals(initialForm[field], edited[field]))) {
      continue;
    }
    final bool journal = identical(fields, content) || identical(fields, homework) || identical(fields, visibility);
    if (journal && latest['journalAccess'] == 'locked') {
      locked = true;
      continue;
    }
    if (fields.any((field) => !equality.equals(original[field], latest[field])) && fields.any((field) => !equality.equals(edited[field], latest[field]))) {
      conflict = true;
    }
    for (final field in fields) {
      if (edited.containsKey(field)) {
        result[field] = edited[field];
      } else {
        result.remove(field);
      }
    }
  }
  return (data: result, conflict: conflict, locked: locked);
}
