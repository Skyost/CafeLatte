import assert from 'node:assert/strict'
import test from 'node:test'
import { createSessionHandle, teacherPlanningJournal, type TimetableClassLesson } from '@cafe-latte/pawnote'
import { repeatsLastRead, timetableCandidates } from '../server/pronote/weekly-planning.ts'
import { nativeJournal } from '../shared/teacher-journal.ts'
import { deviceJournalPage } from '../server/pronote/device-journal.ts'

const group = { N: 'class', G: 1, L: '6 A' }
const course = { id: 'course', startDate: new Date(2026, 11, 7, 9), groupNames: [group.L], subject: { id: 'math', name: 'Maths' } }
const service = { estUneMatiereDuProf: true, N: 'math', L: 'Maths', listeRessources: { V: [{ N: 'teacher' }, { N: 'math' }] } }
const block = { N: 'block', descriptif: { V: 'Fractions' }, categorie: { V: { L: 'TP' } }, ListePieceJointe: { V: [] } }
const assignment = { ...block, N: 'work', cours: { V: { N: 'course' } }, PourLe: { V: '10/12/2026' } }
const journal = { N: 'journal', cours: { V: { N: '0' } }, verrouille: false, listeContenus: { V: [block] }, ListeTravailAFaire: { V: [assignment] } }
const slot = { N: course.id, numeroSemaine: 15, date: { V: '07/12/2026 09:00:00' }, avecEdition: true, cdt: { V: journal } }

test('simultaneous lessons prefer the original occurrence and keep genuinely ambiguous matches unresolved', () => {
  const maths = { ...course, subject: { ...course.subject, inGroups: false } }
  const science = { ...maths, id: 'physics', subject: { ...maths.subject, name: 'Physique' } }
  const start = course.startDate.toISOString()
  const candidates = [maths, science]
  assert.deepEqual(timetableCandidates(candidates, start, undefined, '6 A', 'MATHS – 6 A'), [maths])
  assert.deepEqual(timetableCandidates(candidates, start, JSON.stringify([science.id, start]), '6 A', 'Maths'), [science])
  const duplicate = { ...maths, id: 'other' }
  assert.deepEqual(timetableCandidates([...candidates, duplicate], start, undefined, '6 A', 'Maths'), [maths, duplicate])
  assert.deepEqual(timetableCandidates([], start, undefined, '6 A', 'Maths'), [])
})

test('a weekly teacher read preserves assignments and category labels in the notebook', async () => {
  const session = createSessionHandle(async (request) => {
    const data = JSON.parse(String(request.content)).id === 'CDTPlanning'
      ? { listeCours: { V: [slot] } }
      : { listeMatieres: { V: [service] } }
    return { status: 200, headers: new Headers(), content: JSON.stringify({ dataSec: { data } }) }
  })
  Object.assign(session, {
    information: { url: 'https://test.invalid/pronote', id: 123, order: 2, accountKind: 8,
      aesKey: 'a'.repeat(16), aesIV: 'b'.repeat(16), skipCompression: true, skipEncryption: true },
    instance: { version: [2026, 1, 0] },
    user: { authorizations: { tabs: [28, 244] } }
  })
  const page = (await teacherPlanningJournal(session, group, course as TimetableClassLesson, 15))?.journal
  assert.deepEqual(deviceJournalPage(page, course.id)?.assignments, [{ text: 'Fractions', due: '10/12/2026' }])
  assert.equal(nativeJournal(page, course.id).categories?.[0]?.name, 'TP')
})

test('a shared week is used only when it repeats the last observation of the lesson', () => {
  const remote = { content: [{ id: 'block', title: '' }], homework: [] }
  const observed = (content: unknown, homework: unknown = []) => [
    { field: 'content', native_observed: JSON.stringify(content) },
    { field: 'homework', native_observed: JSON.stringify(homework) }
  ]
  const categories = [{ key: 'b:block', title: '', name: 'TP' }]
  assert.equal(repeatsLastRead([], remote, undefined, categories), true)
  assert.equal(repeatsLastRead(observed(remote.content), remote, categories, categories), true)
  assert.equal(repeatsLastRead(observed([{ id: 'block', title: 'Plus récent' }]), remote, categories, categories), false)
  assert.equal(repeatsLastRead(observed(remote.content), remote, [{ ...categories[0], name: 'Cours' }], categories), false)
  // An earlier empty week cannot hide content observed since.
  assert.equal(repeatsLastRead(observed([]), undefined, categories, undefined), true)
  assert.equal(repeatsLastRead(observed(remote.content), undefined, categories, undefined), false)
})
