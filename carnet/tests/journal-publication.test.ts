import assert from 'node:assert/strict'
import test from 'node:test'
import { publishLesson, type JournalReply } from '../app/utils/journal-publication.ts'

const reply = (key: string, fields: JournalReply['fields'], extra: Partial<JournalReply> = {}): JournalReply => ({
  provider: 'device',
  key,
  fields,
  remote: { content: 'Ancien', homework: '' },
  local: { content: 'Nouveau', homework: 'Exercice 3' },
  ...extra
})

test('une publication applique le type préparé puis envoie chaque section avec la version lue', async () => {
  const calls: Record<string, unknown>[] = []
  const block = { key: 'a1', title: '', name: 'Cours' }
  const answers = [
    reply('k1', { content: { state: 'write', value: 'Nouveau' } }, { categories: [block] }),
    { options: ['Cours', 'Activité'], key: 'k2' },
    { confirmed: true },
    reply('k3', { content: { state: 'write', value: 'Nouveau' }, homework: { state: 'write', value: 'Exercice 3' } },
      { categories: [{ ...block, name: 'Activité' }] }),
    reply('k4', { content: { state: 'equal' }, homework: { state: 'write', value: 'Exercice 3' } }, { published: true }),
    reply('k5', { content: { state: 'equal' }, homework: { state: 'equal' } }, { published: true })
  ]
  const steps: string[] = []
  const outcome = await publishLesson(async <T>(body: Record<string, unknown>) => {
    calls.push(body)
    return answers.shift() as T
  }, 'lecon', { single: 'Activité' }, async () => assert.fail('aucun brouillon à confirmer'), step => steps.push(step))
  assert.deepEqual(calls.map(c => c.action), ['read', 'categoryChoices', 'categorySet', 'read', 'write', 'write'])
  assert.equal(calls[2]!.key, 'k2')
  assert.deepEqual([calls[4]!.field, calls[4]!.key, calls[4]!.expected], ['content', 'k3', 'Ancien'])
  assert.deepEqual([calls[5]!.field, calls[5]!.key], ['homework', 'k4'])
  assert.deepEqual(outcome.published, ['content', 'homework'])
  assert.deepEqual(outcome.types, ['Activité'])
  assert.deepEqual(steps, ['read', 'type', 'read', 'content', 'homework'])
})

test('la publication utilise la clé du deuxième contenu réconciliée à la lecture', async () => {
  const blocks = [{ key: 'a1', title: 'Introduction', name: 'Cours' }, { key: 'b2', title: 'Atelier', name: 'Cours' }]
  const answers = [
    reply('k1', {}, { categories: blocks, categoryDrafts: { b2: 'TP' } }),
    { options: ['Cours', 'TP'] },
    { confirmed: true },
    reply('k2', {}, { categories: [blocks[0]!, { ...blocks[1]!, name: 'TP' }], categoryDrafts: {} })
  ]
  const calls: Record<string, unknown>[] = []
  const outcome = await publishLesson(async <T>(body: Record<string, unknown>) => {
    calls.push(body)
    return answers.shift() as T
  }, 'lecon', {}, async () => true)
  assert.deepEqual(calls.map(c => [c.action, c.index]), [['read', undefined], ['categoryChoices', 1], ['categorySet', 1], ['read', undefined]])
  assert.deepEqual(outcome.types, ['TP'])
})

test('une publication s’arrête si le professeur refuse de publier les autres brouillons', async () => {
  const calls: string[] = []
  const outcome = await publishLesson(async <T>(body: Record<string, unknown>) => {
    calls.push(String(body.action))
    return reply('k1', { content: { state: 'write', value: 'Nouveau', whole: true } }) as T
  }, 'lecon', {}, async () => false)
  assert.deepEqual(calls, ['read'])
  assert.equal(outcome.declined, true)
  assert.deepEqual(outcome.published, [])
})

test('un type absent de la liste de l’établissement est signalé sans bloquer l’envoi', async () => {
  const answers = [
    reply('k1', { content: { state: 'write', value: 'Nouveau' } }, { categories: [{ key: 'a1', title: '', name: 'Cours' }] }),
    { options: ['Cours'], key: 'k2' },
    reply('k3', { content: { state: 'equal' } }, { published: true })
  ]
  const keys: unknown[] = []
  const outcome = await publishLesson(async <T>(body: Record<string, unknown>) => {
    keys.push(body.key)
    return answers.shift() as T
  }, 'lecon', { a1: 'Évaluation' }, async () => true)
  assert.deepEqual(outcome.unknownTypes, ['Évaluation'])
  assert.deepEqual(outcome.published, ['content'])
  assert.equal(keys[2], 'k2')
})

test('aucun envoi n’est tenté sur un cahier verrouillé ou à départager', async () => {
  for (const fields of [{ content: { state: 'conflict' } }, { content: { state: 'localDraft' } }]) {
    let count = 0
    const outcome = await publishLesson(async <T>() => {
      count++
      return reply('k1', fields, { journalAccess: 'locked' }) as T
    }, 'lecon', { single: 'Activité' }, async () => true)
    assert.equal(count, 1)
    assert.deepEqual(outcome.published, [])
  }
})

test('une seconde rubrique non confirmée conserve le résultat de la première', async () => {
  const write = { state: 'write' }
  const answers = [
    reply('k1', { content: write, homework: write }),
    reply('k2', { content: { state: 'equal' }, homework: write }, { published: true }),
    reply('k3', { homework: write })
  ]
  const outcome = await publishLesson(async <T>() => answers.shift() as T, 'lecon', {}, async () => true)
  assert.deepEqual(outcome.published, ['content'])
  assert.match(outcome.writeError!.message, /pas confirmé/)
  assert.equal(outcome.reply.fields.homework?.state, 'write')
})
