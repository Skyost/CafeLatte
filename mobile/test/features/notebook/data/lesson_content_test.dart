import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
