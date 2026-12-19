import test from 'node:test'
import assert from 'node:assert/strict'
import ICAL from 'ical.js'
import { exportCalendar } from '../shared/calendar-export.ts'
import type { PlannerItem } from '../shared/planner.ts'

const origin = 'https://carnet.example.org'
const lesson: PlannerItem = {
  id: 'fa4528d8-6ab1-4364-8fee-610326850ed9', revision: 3, deleted: false,
  data: {
    kind: 'lesson', title: 'Mathématiques - 4ᵉ A', group: '4ᵉ A', location: 'Salle 2, bât. B',
    start: '2026-03-29T01:30:00+01:00', end: '2026-03-29T03:30:00+02:00', reminderMinutes: 15,
    content: 'Confidentiel', homework: 'Confidentiel', lessonTitle: 'Confidentiel', schoolPortal: 'Confidentiel'
  }
}

test('fichier iCalendar relu par ical.js, fuseau, rappel, lien de fiche et champs privés', () => {
  const file = exportCalendar([lesson], origin)
  assert.doesNotMatch(file, /Confidentiel/)
  assert.ok(file.endsWith('END:VCALENDAR\r\n'))
  const calendar = new ICAL.Component(ICAL.parse(file))
  const event = calendar.getFirstSubcomponent('vevent')!
  const parsed = new ICAL.Event(event)
  assert.equal(parsed.summary, 'Mathématiques · 4ᵉ A')
  assert.equal(parsed.location, 'Salle 2, bât. B')
  assert.equal(parsed.startDate.toString(), '2026-03-29T00:30:00Z')
  assert.equal(parsed.endDate.toString(), '2026-03-29T01:30:00Z')
  assert.equal(parsed.uid, lesson.id + '@carnet.example.org')
  assert.equal(parsed.sequence, 3)
  assert.equal(event.getFirstPropertyValue('url'), origin + '/carnet?evenement=' + lesson.id)
  assert.equal(event.getFirstSubcomponent('valarm')!.getFirstPropertyValue('trigger')!.toString(), '-PT15M')
})

test('propriétés protégées, pliage UTF-8 et alarme à l’heure prévue', () => {
  const title = 'Été 🎓'.repeat(30) + ',;\\\r\nEND:VEVENT\rBEGIN:VEVENT'
  const file = exportCalendar([{ ...lesson, data: { kind: 'task', start: lesson.data.start, title, reminderMinutes: 0 } }], origin)
  for (const line of file.split('\r\n')) {
    assert.ok(Buffer.byteLength(line) <= 75)
  }
  assert.doesNotMatch(file, /DTEND|�/)
  assert.match(file, /TRIGGER:PT0S/)
  const entries = new ICAL.Component(ICAL.parse(file)).getAllSubcomponents('vevent')
  assert.equal(entries.length, 1)
  assert.equal(new ICAL.Event(entries[0]!).summary, title.replace(/\r\n?/g, '\n'))
})

test('les suppressions, annulations, tâches terminées, notes et fiches sans date restent hors du flux', () => {
  const file = exportCalendar([
    { ...lesson, deleted: true },
    ...['cancelled', 'absent'].map(sourceStatus => ({ ...lesson, data: { ...lesson.data, sourceStatus } })),
    { ...lesson, data: { ...lesson.data, kind: 'task', done: true } },
    { ...lesson, data: { ...lesson.data, kind: 'note' } },
    { ...lesson, data: { kind: 'task', title: 'À faire' } }
  ], origin)
  assert.doesNotMatch(file, /VEVENT|VALARM/)
  for (const kind of ['meeting', 'council', 'task'] as const) {
    const event = exportCalendar([{ ...lesson, data: { kind, title: 'Conseil', start: lesson.data.start } }], origin)
    assert.match(event, /SUMMARY:Conseil/)
    assert.doesNotMatch(event, /VALARM/)
  }
})
