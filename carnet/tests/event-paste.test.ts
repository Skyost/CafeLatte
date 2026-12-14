import assert from 'node:assert/strict'
import test from 'node:test'
import { eventContent, pastedEntry, pronoteDownloads } from '../app/utils/event-content.ts'
import { selectedCategory } from '../shared/course-library.ts'
import { lessonCategoryKey } from '../shared/lesson-categories.ts'
import { plainDocument } from '../shared/lesson-document.ts'
import type { ItemData } from '../shared/planner.ts'

const source: ItemData = {
  kind: 'lesson', title: 'Cours source', lessonTitle: 'Angles', content: 'Construire.', contentOps: plainDocument('Construire.'),
  contentId: 'original', lessonCategories: [{ key: lessonCategoryKey('original'), title: 'Angles', name: 'Cours' }],
  categoryDrafts: { [lessonCategoryKey('original')]: 'Devoir sur table' },
  additionalContents: [{ title: 'Manipuler', ops: plainDocument('Tracer.'), attachments: [], plannedCategory: 'Travaux pratiques' }],
  assignments: [{ text: 'Exercice 2' }]
}
const target: ItemData = {
  kind: 'lesson', title: 'Cours cible', group: '4D', lessonTitle: 'Avant', content: 'À remplacer', contentOps: plainDocument('À remplacer'),
  contentId: 'destination', lessonCategories: [{ key: lessonCategoryKey('destination'), title: 'Avant', name: 'Cours' }],
  assignments: [{ text: 'Ancien devoir' }], todos: [{ id: 'todo', text: 'Feutres', done: false }]
}
// The agenda copies a saved lesson with the types its editor shows.
const copied = eventContent({
  ...source,
  plannedCategory: selectedCategory(source, 0, source.contentId, source.plannedCategory),
  additionalContents: source.additionalContents!.map((block, i) => ({ ...block, plannedCategory: selectedCategory(source, i + 1, block.id, block.plannedCategory) }))
})

test('coller et remplacer garde l’identité PRONOTE de la cible et prépare le type copié', () => {
  const saved = pastedEntry(target, copied, true)
  assert.equal(saved.contentId, 'destination')
  assert.equal(saved.lessonTitle, 'Angles')
  assert.equal(saved.content, 'Construire.')
  assert.deepEqual(saved.categoryDrafts, { [lessonCategoryKey('destination')]: 'Devoir sur table' })
  assert.equal(saved.additionalContents![0]!.plannedCategory, 'Travaux pratiques')
  assert.deepEqual(saved.assignments!.map(row => row.text), ['Exercice 2'])
  assert.equal(saved.homework, 'Exercice 2')
  assert.equal(saved.title, 'Cours cible')
  assert.equal(saved.group, '4D')
  assert.deepEqual(saved.todos, target.todos)
  // The source entry and the copy are never changed by a paste.
  assert.equal(target.lessonTitle, 'Avant')
  assert.equal(copied.blocks[0]!.id, undefined)
})

test('coller à la suite ajoute des contenus et des devoirs sans identifiant', () => {
  const saved = pastedEntry(target, copied, false)
  assert.equal(saved.contentId, 'destination')
  assert.equal(saved.content, 'À remplacer')
  assert.deepEqual(saved.additionalContents!.map(block => [block.id, block.title, block.plannedCategory]),
    [[undefined, 'Angles', 'Devoir sur table'], [undefined, 'Manipuler', 'Travaux pratiques']])
  assert.deepEqual(saved.assignments!.map(row => [row.id, row.text]), [[undefined, 'Ancien devoir'], [undefined, 'Exercice 2']])
  // An empty lesson is filled rather than given an empty first content.
  const filled = pastedEntry({ kind: 'lesson', title: 'Vide' }, copied, false)
  assert.equal(filled.lessonTitle, 'Angles')
  assert.equal(filled.additionalContents!.length, 1)
})

test('les documents PRONOTE ne changent pas d’établissement et les notes d’un événement se complètent', () => {
  const withDocument = eventContent({ ...source, schoolId: 'college', attachments: [{ label: 'Fiche.pdf', providerName: 'Fiche.pdf', libraryId: 'fiche' }] })
  assert.throws(() => pastedEntry({ ...target, schoolId: 'lycee' }, withDocument, false), /même établissement/)
  assert.equal(pastedEntry({ ...target, schoolId: 'college' }, withDocument, false).additionalContents![0]!.attachments[0]!.libraryId, 'fiche')
  const meeting: ItemData = { kind: 'meeting', title: 'Conseil', content: 'Ordre du jour' }
  assert.match(pastedEntry(meeting, copied, false).content!, /^Ordre du jour\n\nAngles\nConstruire\./)
  assert.match(pastedEntry(meeting, copied, true).content!, /^Angles\nConstruire\./)
})

test('un document PRONOTE non identifié reste dans la copie pour être téléchargé au collage', () => {
  const lesson = { ...source, schoolId: 'college', attachments: [{ label: 'Fiche.pdf', providerName: 'Fiche.pdf' }, { label: 'Plan.pdf', providerName: 'Plan.pdf', libraryId: 'plan' }] }
  assert.equal(eventContent(lesson).omitted, true)
  const kept = eventContent(lesson, [], 'lecon')
  assert.equal(kept.omitted, false)
  assert.equal(kept.sourceItem, 'lecon')
  assert.deepEqual(pronoteDownloads(kept, 'college').map(file => file.label), ['Fiche.pdf'])
  assert.deepEqual(pronoteDownloads(kept, 'lycee').map(file => file.label), ['Fiche.pdf', 'Plan.pdf'])
})
