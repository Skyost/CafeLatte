import assert from 'node:assert/strict'
import test from 'node:test'
import { homeworkForLesson } from '../app/utils/lesson-homework.ts'
import { nextLesson } from '../shared/next-lesson.ts'
import { type ItemData, type PlannerItem, timetableTitle } from '../shared/planner.ts'

function lesson(id: string, start: string, extra: Partial<ItemData> = {}): PlannerItem {
  return { id, revision: 1, deleted: false, data: { kind: 'lesson', title: 'Mathématiques', group: '4D', start, ...extra } }
}

test('le titre affiché omet uniquement la classe répétée à la fin du nom du cours', () => {
  const data = { kind: 'lesson', title: 'Mathématiques - 4D', group: '4D' } as const
  assert.equal(timetableTitle(data), 'Mathématiques')
  assert.equal(data.title, 'Mathématiques - 4D')
  assert.equal(timetableTitle({ ...data, title: 'Collège Létot - Bayeux' }), 'Collège Létot - Bayeux')
  assert.equal(timetableTitle({ ...data, group: '' }), data.title)
  assert.equal(timetableTitle({ ...data, kind: 'meeting' }), data.title)
})

test('la prochaine séance respecte la période affichée, les bornes horaires et les masquages', () => {
  const now = new Date('2026-03-26T14:00:00')
  const friday = lesson('vendredi', '2026-03-27T09:00:00')
  const monday = lesson('lundi', '2026-03-30T09:00:00')
  const earlier = lesson('passé', '2026-03-26T13:00:00', { end: now.toISOString() })
  const items = [monday, earlier, friday, lesson('annulé', now.toISOString(), { sourceStatus: 'cancelled' }),
    lesson('disparu', now.toISOString(), { sourceStatus: 'absent', hiddenByAbsence: true }),
    lesson('caché', now.toISOString(), { hidden: true }), { ...earlier, hiddenByRule: true },
    { ...lesson('supprimé', now.toISOString()), deleted: true }, lesson('réunion', now.toISOString(), { kind: 'meeting' })]
  assert.equal(nextLesson(items, now), undefined)
  assert.deepEqual(nextLesson(items, now, new Date('2026-03-23T12:00:00'), new Date('2026-03-29T12:00:00')), { item: friday, current: false })
  assert.equal(nextLesson(items, now, new Date('2026-03-25T12:00:00')), undefined)
  assert.deepEqual(nextLesson(items, now, new Date(monday.data.start!)), { item: monday, current: false })
  assert.deepEqual(nextLesson(items, new Date(friday.data.start!)), { item: friday, current: true })
})

test('le travail attendu réunit « Donné le » et les échéances du carnet sans modifier le travail à donner', () => {
  const target = lesson('séance', '2027-01-05T14:00:00', {
    schoolId: 'college',
    sourceDescription: '<strong>Donné le 15/12 :</strong><div>Tracer ABC.</div>Figure.pdf\n<strong>Donné le 16/12 :</strong><div>Lire la leçon.</div>\n<strong>Pour le 12/01 :</strong><div>Travail futur.</div>'
  })
  const previous = lesson('source', '2026-12-15T10:00:00', {
    schoolId: 'college', assignments: [
      { text: 'Tracer ABC.', due: '05/01', attachments: [{ label: 'Figure.pdf', providerName: 'Figure.pdf' }] },
      { text: 'Vérifier le calcul.', due: '2027-01-05' }, { text: 'Autre jour.', due: '06/01/2027' }
    ]
  })
  const items = [target, previous, { ...previous, id: 'autre classe', data: { ...previous.data, group: '5A' } },
    { ...previous, id: 'autre collège', data: { ...previous.data, schoolId: 'autre' } },
    { ...previous, id: 'l’an dernier', data: { ...previous.data, start: '2025-12-15T10:00:00', assignments: [{ text: 'Ancien', due: '05/01' }] } }]
  const due = homeworkForLesson(target, items)
  assert.deepEqual(due.map(row => row.text), ['Tracer ABC.', 'Lire la leçon.', 'Vérifier le calcul.'])
  assert.equal(due[0]?.itemId, previous.id)
  assert.equal(due[0]?.attachments[0]?.providerName, 'Figure.pdf')
  assert.equal(target.data.assignments, undefined)
})
