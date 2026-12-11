import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('le titre affiché omet uniquement la classe répétée à la fin du nom du cours', () {
    Entry entry(String title, {String kind = 'lesson', String? group = '4D'}) => Entry(
      id: 'séance',
      data: {'kind': kind, 'title': title, 'group': ?group},
      revision: 1,
      dirty: false,
      deleted: false,
      generation: 0,
      conflict: null,
    );
    final Entry lesson = entry('Mathématiques - 4D');
    check(lesson.timetableTitle).equals('Mathématiques');
    check(lesson.title).equals('Mathématiques - 4D');
    check(entry('Collège Létot - Bayeux').timetableTitle).equals('Collège Létot - Bayeux');
    check(entry(lesson.title, group: null).timetableTitle).equals(lesson.title);
    check(entry(lesson.title, kind: 'meeting').timetableTitle).equals(lesson.title);
  });

  test('une séance est complétée par un titre, un texte ou un document, dans n’importe quel bloc', () {
    check(hasLessonContent({'kind': 'lesson', 'title': 'Mathématiques'})).isFalse;
    check(hasLessonContent({'kind': 'lesson', 'content': '  \n'})).isFalse;
    check(hasLessonContent({'kind': 'lesson', 'lessonTitle': 'Fractions'})).isTrue;
    check(hasLessonContent({'kind': 'lesson', 'content': 'Exercices 1 à 4'})).isTrue;
    check(
      hasLessonContent({
        'kind': 'lesson',
        'attachments': [
          {'name': 'fiche.pdf'},
        ],
      }),
    ).isTrue;
    check(
      hasLessonContent({
        'kind': 'lesson',
        'additionalContents': [
          {
            'title': '',
            'ops': [
              {'insert': 'Correction\n'},
            ],
          },
        ],
      }),
    ).isTrue;
    check(
      hasLessonContent({
        'kind': 'lesson',
        'additionalContents': [
          {
            'title': '',
            'ops': [
              {'insert': '\n'},
            ],
            'attachments': [
              {'name': 'fiche.pdf'},
            ],
          },
        ],
      }),
    ).isTrue;
    check(hasLessonContent({'kind': 'meeting', 'content': 'Ordre du jour'})).isFalse;
  });
}
