import test from 'node:test'
import assert from 'node:assert/strict'
import {
  accessAfterRead,
  applyLessonCategories,
  categoryReadState,
  journalIsReadOnly,
  nativeJournal
} from '../shared/teacher-journal.ts'
import type { ItemData } from '../shared/planner.ts'

const wrap = (V: unknown) => ({ V })
const row = (N: string, L: string, category: string) => ({ N, L, categorie: wrap({ L: category }) })
const journal = (rows: unknown[], locked = false, id = 'seance') => ({
  cours: wrap({ N: id }), verrouille: locked, listeContenus: wrap(rows)
})
const read = (...rows: unknown[]) => nativeJournal({ listeCahiersDeTexte: wrap(rows), voirTousLeCDTetCharge: true }, 'seance')

test('les catégories du cahier correspondent au cours et à chacun de ses contenus', () => {
  const result = read(journal([], false, 'autre'), journal([row('a', 'Fractions', 'Cours'), row('b', 'Mesure', 'TP')]))
  assert.equal(result.access, 'editable')
  assert.deepEqual(result.categories?.map(b => b.name), ['Cours', 'TP'])
  assert.deepEqual(read(journal([], true)), { access: 'locked', categories: [] })
  assert.deepEqual(read(), { missing: true })
  assert.deepEqual(read(journal([], true, 'autre')), {})
  assert.deepEqual(nativeJournal({}, 'seance'), {})
  assert.deepEqual(nativeJournal({ listeCahiersDeTexte: wrap([]) }, 'seance'), {})
})

test('un bloc sans catégorie explicite garde son identité et les types des autres blocs', () => {
  for (const N of ['0', 0]) {
    const result = read(journal([
      { N: 'a', categorie: { _T: 24, V: { N, G: 0, libelleIcone: '' } } },
      row('b', 'Construction', 'TP')
    ]))
    assert.deepEqual(result.categories, read(journal([
      { N: 'a' }, row('b', 'Construction', 'TP')
    ])).categories)
    assert.deepEqual(result.categories?.map(b => b.name), ['Aucune', 'TP'])
    assert.equal(categoryReadState(result, result.access, true), undefined)
  }
  const unidentified = read(journal([{ N: 'a', categorie: wrap({ N: '42', G: 0 }) }]))
  assert.equal(categoryReadState(unidentified, unidentified.access, true), 'unknown')
})
test('un cahier introuvable laisse la préparation ouverte et conserve un verrou explicite', () => {
  const missing = read()
  assert.equal(journalIsReadOnly('unavailable'), false)
  assert.equal(accessAfterRead('unavailable', missing), undefined)
  assert.equal(accessAfterRead('editable', missing), 'editable')
  assert.equal(accessAfterRead('locked', missing), 'locked')
  assert.equal(accessAfterRead('locked', read(journal([], false, 'autre'))), 'locked')
  assert.equal(accessAfterRead('unavailable', read(journal([], false))), 'editable')
  assert.equal(accessAfterRead('unavailable', read(journal([], true))), 'locked')
  assert.equal(categoryReadState(missing, 'editable', true), undefined)
})
test('les brouillons suivent leur contenu quand la source de lecture change', () => {
  const data: ItemData = {
    kind: 'lesson',
    title: 'Maths',
    lessonCategories: [{ key: 'b1', title: 'Fractions', name: 'Cours' }],
    categoryDrafts: {
      b1: 'TP'
    }
  }
  const blocks = read(journal([row('a', 'Fractions', 'Cours')])).categories!
  applyLessonCategories(data, blocks)
  assert.deepEqual(data.categoryDrafts, { [blocks[0]!.key]: 'TP' })
  applyLessonCategories(data, [{ ...blocks[0]!, name: 'TP' }])
  assert.deepEqual(data.categoryDrafts, {})
})

test('la relecture du type tient compte des droits connus et du contenu publié', () => {
  for (const access of ['locked', 'unavailable'] as const) {
    assert.equal(categoryReadState(undefined, access, true), undefined)
    assert.equal(categoryReadState(undefined, access, true, true), undefined)
    assert.equal(categoryReadState(undefined, access, false), undefined)
  }
  assert.equal(categoryReadState(undefined, undefined, false), undefined)
  assert.equal(categoryReadState(undefined, undefined, true), 'unknown')
  assert.equal(categoryReadState(undefined, undefined, true, true), 'rateLimited')
  assert.equal(categoryReadState({ categories: [] }, 'editable', true, true), undefined)
  assert.equal(categoryReadState(undefined, 'editable', false), 'unknown')
  assert.equal(categoryReadState({ categories: [] }, 'editable', true), undefined)
  assert.equal(categoryReadState(undefined, undefined, true, true, true), 'stale')
  assert.equal(categoryReadState(undefined, 'editable', true, false, true), 'stale')
  assert.equal(categoryReadState(undefined, 'locked', true, true, true), undefined)
  assert.equal(categoryReadState({ categories: [] }, 'editable', true, true, true), undefined)
})
