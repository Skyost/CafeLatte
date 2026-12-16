import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/editor/domain/lesson_draft_update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const Json original = {'kind': 'lesson', 'content': 'Fractions'};
  const Json form = {...original, 'contentOps': <dynamic>[], 'hidden': false, 'todos': <dynamic>[]};

  test('an updated lesson keeps its remote journal while a private reminder is edited', () {
    final ({Json data, bool conflict, bool locked}) result = mergeLessonDraft(
      original: original,
      initialForm: form,
      edited: {...form, 'reminderMinutes': 30},
      latest: {...original, 'content': 'Correction', 'contentId': 'confirmed'},
    );
    expect(result.conflict, isFalse);
    expect(result.data, {'kind': 'lesson', 'content': 'Correction', 'contentId': 'confirmed', 'reminderMinutes': 30});
  });

  test('overlapping journal edits need a choice and never replace homework', () {
    final ({Json data, bool conflict, bool locked}) result = mergeLessonDraft(
      original: original,
      initialForm: form,
      edited: {...form, 'content': 'Brouillon'},
      latest: {...original, 'content': 'Cours', 'homework': 'Exercice 2'},
    );
    expect(result.conflict, isTrue);
    expect(result.data['content'], 'Brouillon');
    expect(result.data['homework'], 'Exercice 2');
  });

  test('visibility mode and date stay together when the journal changes', () {
    const Json scheduled = {...original, 'publicationDate': '2026-12-18'};
    for (final bool locked in [true, false]) {
      final ({Json data, bool conflict, bool locked}) result = mergeLessonDraft(
        original: scheduled,
        initialForm: scheduled,
        edited: {...original, 'publicationMode': 'automatic'},
        latest: {...scheduled, 'content': 'Nouveau', if (locked) 'journalAccess': 'locked'},
      );
      expect(result.locked, locked);
      expect(result.data['content'], 'Nouveau');
      expect(result.data['publicationMode'], locked ? null : 'automatic');
      expect(result.data['publicationDate'], locked ? '2026-12-18' : null);
    }
  });

  test('a journal locked during editing keeps its remote content', () {
    final ({Json data, bool conflict, bool locked}) result = mergeLessonDraft(
      original: original,
      initialForm: form,
      edited: {...form, 'content': 'Brouillon'},
      latest: {...original, 'journalAccess': 'locked'},
    );
    expect(result.locked, isTrue);
    expect(result.data['content'], 'Fractions');
  });
}
