import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';

/// Rich-text operations of a paragraph list, as stored by the lesson editor.
List<Json> _ops(List<String> lines) => [
  for (final String line in lines) {'insert': '$line\n'},
];

/// Plain text of a paragraph list, as stored next to its rich-text operations.
String _text(List<String> lines) => lines.join('\n');

/// The fictional notebook of a mathematics teacher, written for store screenshots.
///
/// Its lessons fill the week around [day] so that the day, week and class screen views look like a real school week.
final class DemoNotebook {
  /// Creates the notebook around the displayed [day].
  DemoNotebook({required this.day}) : monday = DateTime(day.year, day.month, day.day + 1 - day.weekday);

  /// Day shown by the agenda in the screenshots.
  final DateTime day;

  /// Monday of the displayed week.
  final DateTime monday;

  /// Moment at which the screenshots are taken: a Tuesday morning, at the time shown by the status bar.
  static final DateTime moment = DateTime(2026, 3, 10, 8, 15);

  /// Identifier of the lesson opened by the lesson screenshot.
  static const String featuredLesson = 'demo-lesson-featured';

  /// Lesson title of the featured lesson, used to find it in the agenda.
  static const String featuredLessonTitle = 'Comparer des fractions';

  /// Title of the class screen opened by the projection screenshot.
  static const String boardTitle = 'Activité fractions';

  /// UTC timestamp of [hour]:[minute] on the given weekday of the displayed week, Monday being 1.
  String _at(int weekday, int hour, [int minute = 0]) => DateTime(monday.year, monday.month, monday.day + weekday - 1, hour, minute).toUtc().toIso8601String();

  /// Due date of homework on the given weekday, in the format written by the lesson editor.
  String _due(int weekday) {
    final DateTime date = DateTime(monday.year, monday.month, monday.day + weekday - 1);
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  /// A one-hour mathematics lesson.
  Json _lesson(int weekday, int hour, String group, String room, {int minutes = 55, Json extra = const {}}) => {
    'kind': 'lesson',
    'title': 'Mathématiques',
    'group': group,
    'location': room,
    'start': _at(weekday, hour),
    'end': _at(weekday, hour, minutes),
    ...extra,
  };

  /// Lesson content shown in the day view and in the lesson screen.
  Json _content(String title, List<String> lines, {List<Json> assignments = const [], List<Json> attachments = const [], List<Json> todos = const []}) => {
    'lessonTitle': title,
    'content': _text(lines),
    'contentOps': _ops(lines),
    'assignments': assignments,
    'attachments': attachments,
    'todos': todos,
  };

  /// Every entry of the notebook, by identifier.
  Map<String, Json> get entries {
    final int today = day.weekday;
    final int next = today == 5 ? 1 : today + 1;
    return {
      // The displayed day.
      'demo-lesson-1': _lesson(
        today,
        8,
        '6e B',
        'Salle 104',
        extra: _content('Nombres décimaux', ['Rituel : calcul mental', 'Placer des décimaux sur une droite graduée']),
      ),
      featuredLesson: _lesson(
        today,
        9,
        '5e A',
        'Salle 104',
        extra: {
          ..._content(
            featuredLessonTitle,
            [
              'Activité d’introduction : les parts de pizza',
              'Trace écrite : deux fractions de même dénominateur se comparent par leurs numérateurs.',
              'Exercices 12 et 14 page 58',
            ],
            assignments: [
              {'id': 'demo-homework-1', 'text': 'Exercices 15 et 16 page 59', 'due': _due(next)},
              {'id': 'demo-homework-2', 'text': 'Apprendre la leçon sur les fractions égales', 'due': _due(next)},
            ],
            attachments: [
              {'label': 'Fiche d’activité.pdf', 'url': 'https://example.org/fractions.pdf'},
              {'label': 'Animation GeoGebra', 'url': 'https://www.geogebra.org/'},
            ],
            todos: [
              {'id': 'demo-todo-1', 'text': 'Photocopier la fiche d’activité', 'done': true},
              {'id': 'demo-todo-2', 'text': 'Réserver le vidéoprojecteur', 'done': false},
            ],
          ),
          'reminderMinutes': 30,
        },
      ),
      'demo-lesson-3': _lesson(
        today,
        11,
        '3e D',
        'Salle 210',
        extra: _content('Théorème de Thalès', ['Correction du devoir maison', 'Démonstration guidée']),
      ),
      'demo-lesson-4': _lesson(today, 14, '4e C', 'Salle 104', extra: _content('Puissances de 10', ['Écriture scientifique'])),
      'demo-meeting': {
        'kind': 'meeting',
        'title': 'Conseil pédagogique',
        'location': 'Salle des professeurs',
        'start': _at(today, 16, 30),
        'end': _at(today, 17, 30),
      },
      // The rest of the week.
      for (final (int weekday, List<(int, String, String)> slots) in [
        (1, [(8, '3e D', 'Salle 210'), (10, '6e B', 'Salle 104'), (13, '4e C', 'Salle 104'), (15, '5e A', 'Salle 104')]),
        (2, [(9, '4e C', 'Salle 104'), (10, '3e D', 'Salle 210'), (14, '6e B', 'Salle 104')]),
        (3, [(8, '5e A', 'Salle 104'), (9, '6e B', 'Salle 104'), (10, '3e D', 'Salle 210')]),
        (4, [(8, '4e C', 'Salle 104'), (10, '5e A', 'Salle 104'), (13, '3e D', 'Salle 210'), (15, '6e B', 'Salle 104')]),
        (5, [(9, '3e D', 'Salle 210'), (10, '4e C', 'Salle 104'), (14, '5e A', 'Salle 104')]),
      ])
        if (weekday != today)
          for (final (int hour, String group, String room) in slots) 'demo-lesson-$weekday-$hour': _lesson(weekday, hour, group, room),
      'demo-council': {
        'kind': 'council',
        'title': 'Conseil de classe 3e D',
        'location': 'Salle 12',
        'start': _at(next, 17),
        'end': _at(next, 18, 30),
      },
      'demo-task-copies': {
        'kind': 'task',
        'title': 'Rendre les copies de 4e C',
        'start': _at(next, 8),
        'done': false,
      },
      // Notes and tasks.
      'demo-task-1': {'kind': 'task', 'title': 'Commander des compas pour la 6e B', 'done': false},
      'demo-task-2': {'kind': 'task', 'title': 'Préparer le brevet blanc', 'done': false},
      'demo-task-3': {'kind': 'task', 'title': 'Saisir les notes du contrôle', 'done': true},
      'demo-note-1': {
        'kind': 'note',
        'title': 'Sortie au musée des Arts et Métiers',
        'content': 'Demander l’autorisation au chef d’établissement et prévenir la vie scolaire.',
      },
      'demo-note-2': {
        'kind': 'note',
        'title': 'Idées pour la semaine des maths',
        'content': 'Escape game sur les nombres premiers, rallye calcul mental.',
      },
      // Links.
      'demo-link-1': {'kind': 'link', 'title': 'GeoGebra', 'url': 'https://www.geogebra.org/'},
      'demo-link-2': {'kind': 'link', 'title': 'MathALÉA', 'url': 'https://coopmaths.fr/alea/'},
      'demo-link-3': {'kind': 'link', 'title': 'Éduscol', 'url': 'https://eduscol.education.fr/'},
      'demo-link-4': {'kind': 'link', 'title': 'Lumni', 'url': 'https://www.lumni.fr/'},
      // Class screens.
      'demo-board': {
        'kind': 'board',
        'title': boardTitle,
        'layout': {
          'columns': 2,
          'background': 'chalk',
          'widgets': [
            {'id': 'demo-instruction', 'type': 'instruction', 'text': 'Rangez les fractions dans l’ordre croissant', 'span': 2},
            {'id': 'demo-timer', 'type': 'timer', 'minutes': 12},
            {
              'id': 'demo-steps',
              'type': 'steps',
              'text': 'Lire l’énoncé\nChercher seul\nComparer en binôme\nMise en commun',
              'step': 1,
            },
          ],
        },
      },
      'demo-board-2': {
        'kind': 'board',
        'title': 'Accueil des 6e',
        'layout': {
          'columns': 2,
          'background': 'slate',
          'widgets': [
            {'id': 'demo-clock', 'type': 'clock'},
            {'id': 'demo-lesson', 'type': 'lesson'},
          ],
        },
      },
    };
  }

  /// Writes every entry into the device notebook of [scope].
  void seed(AgendaStore store, String scope) {
    store
      ..setHolidayTerritory('off')
      ..setHideEmptyWeekends(true);
    for (final MapEntry<String, Json> entry in entries.entries) {
      store.edit(scope, entry.key, entry.value, expectedGeneration: null);
    }
  }
}
