import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/school/domain/journal_publication.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds a server reply whose sections have the given states.
Json reply(String key, Json fields, [Json extra = const {}]) => {
  'provider': 'device',
  'key': key,
  'fields': fields,
  'remote': {'content': 'Ancien', 'homework': ''},
  'local': {'content': 'Nouveau', 'homework': 'Exercice 3'},
  ...extra,
};

void main() {
  test('automatic visibility never becomes an immediate publication on an older server', () async {
    final List<String> actions = [];
    await expectLater(
      publishLesson(
        itemId: 'cours',
        drafts: {},
        requireAutomaticVisibility: true,
        confirmWhole: () async => true,
        request: (body) async {
          actions.add(body['action'] as String);
          return reply('old', {
            'content': {'state': 'write'},
          });
        },
      ),
      throwsStateError,
    );
    check(actions).deepEquals(['read']);
  });

  test('applies the prepared type, then sends each section with the version just read', () async {
    final List<Json> calls = [];
    final Json block = {'key': 'a1', 'title': '', 'name': 'Cours'};
    final List<Json> answers = [
      reply(
        'k1',
        {
          'content': {'state': 'write', 'value': 'Nouveau'},
        },
        {
          'categories': [block],
        },
      ),
      {
        'options': ['Cours', 'Activité'],
        'key': 'k2',
      },
      {'confirmed': true},
      reply('k3', {
        'content': {'state': 'write', 'value': 'Nouveau'},
        'homework': {'state': 'write', 'value': 'Exercice 3'},
      }),
      reply(
        'k4',
        {
          'content': {'state': 'equal'},
          'homework': {'state': 'write', 'value': 'Exercice 3'},
        },
        {'published': true},
      ),
      reply(
        'k5',
        {
          'content': {'state': 'equal'},
          'homework': {'state': 'equal'},
        },
        {'published': true},
      ),
    ];
    final List<PublicationStep> steps = [];
    final PublicationOutcome outcome = await publishLesson(
      request: (body) async {
        calls.add(body);
        return answers.removeAt(0);
      },
      itemId: 'lecon',
      drafts: {'single': 'Activité'},
      confirmWhole: () async => fail('No other draft to confirm.'),
      progress: steps.add,
    );
    check(calls.map((c) => c['action'])).deepEquals(['read', 'categoryChoices', 'categorySet', 'read', 'write', 'write']);
    check(calls[2]['key']).equals('k2');
    check([calls[4]['field'], calls[4]['key'], calls[4]['expected']]).deepEquals(['content', 'k3', 'Ancien']);
    check([calls[5]['field'], calls[5]['key']]).deepEquals(['homework', 'k4']);
    check(outcome.published).deepEquals(['content', 'homework']);
    check(outcome.types).deepEquals(['Activité']);
    check(steps).deepEquals([PublicationStep.read, PublicationStep.type, PublicationStep.read, PublicationStep.content, PublicationStep.homework]);
  });

  test('stops when the teacher declines to publish the other drafts', () async {
    final List<Object?> actions = [];
    final PublicationOutcome outcome = await publishLesson(
      request: (body) async {
        actions.add(body['action']);
        return reply('k1', {
          'content': {'state': 'write', 'value': 'Nouveau', 'whole': true},
        });
      },
      itemId: 'lecon',
      drafts: {},
      confirmWhole: () async => false,
    );
    check(actions).deepEquals(['read']);
    check(outcome.declined).equals(true);
    check(outcome.published).deepEquals(<String>[]);
  });

  test('reports a type the school does not offer without blocking the publication', () async {
    final List<Object?> keys = [];
    final List<Json> answers = [
      reply(
        'k1',
        {
          'content': {'state': 'write', 'value': 'Nouveau'},
        },
        {
          'categories': [
            {'key': 'a1', 'title': '', 'name': 'Cours'},
          ],
        },
      ),
      {
        'options': ['Cours'],
        'key': 'k2',
      },
      reply(
        'k3',
        {
          'content': {'state': 'equal'},
        },
        {'published': true},
      ),
    ];
    final PublicationOutcome outcome = await publishLesson(
      request: (body) async {
        keys.add(body['key']);
        return answers.removeAt(0);
      },
      itemId: 'lecon',
      drafts: {'a1': 'Évaluation'},
      confirmWhole: () async => true,
    );
    check(outcome.unknownTypes).deepEquals(['Évaluation']);
    check(outcome.published).deepEquals(['content']);
    check(keys[2]).equals('k2');
  });

  test('keeps the confirmed content when PRONOTE does not confirm the homework', () async {
    final Json ready = {'state': 'write'};
    final List<Json> replies = [
      reply('first', {'content': ready, 'homework': ready}),
      reply(
        'second',
        {
          'content': {'state': 'equal'},
          'homework': ready,
        },
        {'published': true},
      ),
      reply('last', {'homework': ready}),
    ];
    final PublicationOutcome outcome = await publishLesson(
      request: (_) async => replies.removeAt(0),
      itemId: 'seance',
      drafts: {},
      confirmWhole: () async => true,
    );
    check(outcome.published).deepEquals(['content']);
    check(outcome.writeError).isNotNull();
    check(outcome.stateOf('homework')).equals('write');
  });

  test('sends nothing for a locked journal or one changed on both sides', () async {
    for (final String state in ['conflict', 'localDraft']) {
      int count = 0;
      final PublicationOutcome outcome = await publishLesson(
        request: (body) async {
          count++;
          return reply(
            'k1',
            {
              'content': {'state': state},
            },
            {'journalAccess': 'locked'},
          );
        },
        itemId: 'lecon',
        drafts: {'single': 'Activité'},
        confirmWhole: () async => true,
      );
      check(count).equals(1);
      check(outcome.published).deepEquals(<String>[]);
    }
  });
}
