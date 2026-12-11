import assert from 'node:assert/strict'
import test from 'node:test'
import { planningCourses, planningJournal, planningResources, RecentReads, repeatsLastRead, timetableCandidates } from '../server/pronote/weekly-planning.ts'
import { nativeJournal } from '../shared/teacher-journal.ts'
import { deviceJournalPage } from '../server/pronote/device-journal.ts'
import { teacherPlanningJournal } from '../server/pronote/pawnote.ts'
import { RateLimitedError, RequestFN, ServerSideError, type SessionHandle, type TimetableClassLesson } from '@blockshub/pawnote-lts'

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

test('a session without planning authorization does not contact the planning service', async () => {
  const session = { user: { authorizations: { tabs: [28] } } } as unknown as SessionHandle
  assert.equal(await teacherPlanningJournal(session, group, course as TimetableClassLesson, 15), undefined)
})

test('a permitted session shares one weekly result between lessons and stops after a provider refusal', async (t) => {
  const session = () => ({ instance: { version: [2026, 1, 0] }, user: { authorizations: { tabs: [28, 244] } } }) as unknown as SessionHandle
  const read = (owner: SessionHandle, id: string) => teacherPlanningJournal(owner, group, { ...course, id } as TimetableClassLesson, 15)
  let failure: Error | undefined
  const calls: string[] = []
  t.mock.method(RequestFN.prototype, 'send', async function (this: { name: string }) {
    calls.push(this.name)
    if (failure) {
      throw failure
    }
    const result = this.name === 'CDTPlanning' ? { listeCours: { V: [slot, { ...slot, N: 'second' }] } } : { listeMatieres: { V: [service] } }
    return { data: { data: result } }
  })
  const allowed = session()
  assert.equal((await read(allowed, course.id))?.cached, false)
  assert.equal((await read(allowed, 'second'))?.cached, true)
  assert.deepEqual(calls, ['ListeMatieresPublicsCDTPlanning', 'CDTPlanning'])
  // Some servers answer an unauthorized request with a generic error rather than an access denial.
  const refused = session()
  failure = new ServerSideError('Vos droits sont insuffisants pour effectuer cette opération.')
  assert.equal(await read(refused, course.id), undefined)
  assert.equal(await read(refused, course.id), undefined)
  assert.equal(calls.length, 3)
  // A rate limit concerns every request of the session, so it reaches the caller.
  failure = new RateLimitedError()
  await assert.rejects(read(session(), course.id), RateLimitedError)
})

test('only an unambiguous teacher-owned service supplies the resources', () => {
  const services = (entries: unknown[]) => planningResources({ listeMatieres: { V: entries } }, course.subject)
  assert.deepEqual(services([{ ...service, estUneMatiereDuProf: false }, service]), service.listeRessources.V)
  assert.equal(services([{ ...service, estUneMatiereDuProf: false }]), undefined)
  assert.equal(services([service, service]), undefined)
})

test('planning rows must identify the exact occurrence and supply complete sections', () => {
  const read = (...slots: unknown[]) => planningJournal(planningCourses({ listeCours: { V: slots } }), course, 15)
  const parsed = deviceJournalPage(read(slot), course.id)
  assert.deepEqual(parsed?.assignments, [{ text: 'Fractions', due: '10/12/2026' }])
  assert.equal(parsed?.contents[0]?.N, 'block')
  assert.equal(nativeJournal(read(slot), course.id).categories?.[0]?.name, 'TP')
  for (const change of [{ N: 'other' }, { date: { V: '07/12/2026 10:00:00' } }, { numeroSemaine: 16 },
    { annulation: 'Annulé' }, { avecEdition: false }, { cdt: { V: { ...journal, ListeTravailAFaire: undefined } } },
    { cdt: { V: { ...journal, listeContenus: { V: [{ ...block, ListePieceJointe: { V: [{ N: 'file' }] } }] } } } }]) {
    assert.equal(read({ ...slot, ...change }), undefined)
  }
  assert.equal(read(slot, slot), undefined)
  assert.equal(read({ ...slot, cdt: 'illisible' }), undefined)
})

test('a lesson without a journal reads like an empty detailed page', () => {
  const empty = planningJournal(planningCourses({ listeCours: { V: [{ ...slot, cdt: undefined }] } }), course, 15)
  assert.equal(nativeJournal(empty, course.id).missing, true)
  assert.equal(deviceJournalPage(empty, course.id), undefined)
  assert.equal(planningJournal(planningCourses({ listeCours: { V: [{ ...slot, cdt: undefined, annulation: 'Annulé' }] } }), course, 15), undefined)
})

test('weekly reads expire and discard old selections', (t) => {
  t.mock.timers.enable({ apis: ['Date'], now: 100 })
  const cache = new RecentReads<number>()
  for (let i = 0; i < 9; i++) {
    cache.put(String(i), i)
  }
  assert.equal(cache.get('0'), undefined)
  assert.equal(cache.get('1'), 1)
  t.mock.timers.tick(120_000)
  assert.equal(cache.get('1'), undefined)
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
